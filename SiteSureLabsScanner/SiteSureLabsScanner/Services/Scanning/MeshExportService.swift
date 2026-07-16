//
//  MeshExportService.swift
//  SiteSureLabsScanner
//
//  Owns ALL mesh geometry extraction and export logic. Nothing else in the app
//  reads ARMeshAnchor geometry.
//
//  The export runs in two stages, which is what makes it safe under this
//  project's MainActor-by-default isolation:
//
//    1. `snapshots(from:)` — called on the main actor while the (paused)
//       session's anchors are stable. Copies each anchor's Metal buffers into
//       plain Sendable value types (`MeshAnchorSnapshot`). This is a fast,
//       memcpy-scale operation. ARKit types never cross an isolation boundary.
//
//    2. `exportOBJ(_:)` — `nonisolated`, intended to run OFF the main actor
//       (via Task.detached). Bakes each anchor's world transform into its
//       geometry, merges everything into one unified mesh, and streams a
//       Wavefront OBJ file to a temporary location.
//
//  OBJ was chosen over PLY: it is equally standard, trivially writable as
//  text, and opens directly in Blender/MeshLab/CloudCompare. PLY offers no
//  reliability or simplicity advantage for a plain triangle mesh.
//

import ARKit

/// A Sendable, ARKit-free copy of one ARMeshAnchor's geometry.
/// Vertices/normals are packed [x, y, z, x, y, z, …] in anchor-local space.
nonisolated struct MeshAnchorSnapshot: Sendable {
    let vertices: [Float]
    let normals: [Float]
    let indices: [UInt32]
    let transform: simd_float4x4

    var vertexCount: Int { vertices.count / 3 }
    var triangleCount: Int { indices.count / 3 }
}

/// The outcome of a successful OBJ export. The file lives at a temporary URL;
/// ScanStorageService moves it into the scan's folder when the scan is saved.
nonisolated struct MeshExportResult: Sendable {
    let temporaryFileURL: URL
    let vertexCount: Int
    let triangleCount: Int
    let fileSizeBytes: Int64
    let duration: TimeInterval
    /// World-space extents (width × height × depth, meters). Validation only.
    let boundingBoxSize: SIMD3<Float>
}

nonisolated enum MeshExportError: Error {
    case noGeometry
}

nonisolated struct MeshExportService {

    // MARK: - Stage 1: snapshot (fast, main-actor safe)

    /// Copies each anchor's geometry buffers into Sendable snapshots.
    /// Anchors whose buffer layout is not the documented float3/UInt32-triangle
    /// layout are skipped rather than mis-read (this does not occur in practice).
    func snapshots(from anchors: [ARMeshAnchor]) -> [MeshAnchorSnapshot] {
        anchors.compactMap { snapshot(of: $0) }
    }

    private func snapshot(of anchor: ARMeshAnchor) -> MeshAnchorSnapshot? {
        let geometry = anchor.geometry
        let vertexSource = geometry.vertices
        let normalSource = geometry.normals
        let faces = geometry.faces

        // Defensive layout checks — never force-read a buffer we don't understand.
        guard vertexSource.componentsPerVector == 3,
              normalSource.componentsPerVector == 3,
              normalSource.count == vertexSource.count,
              faces.primitiveType == .triangle,
              faces.bytesPerIndex == MemoryLayout<UInt32>.size
        else {
            return nil
        }

        return MeshAnchorSnapshot(
            vertices: copyFloat3Components(of: vertexSource),
            normals: copyFloat3Components(of: normalSource),
            indices: copyTriangleIndices(of: faces),
            transform: anchor.transform
        )
    }

    /// Reads a float3 geometry source component-by-component, honoring the
    /// buffer's offset and stride. Deliberately NOT read as SIMD3<Float>:
    /// the buffer packs 12-byte float3s, while SIMD3<Float> occupies 16 bytes
    /// in Swift memory — binding would over-read every vertex.
    private func copyFloat3Components(of source: ARGeometrySource) -> [Float] {
        let base = source.buffer.contents().advanced(by: source.offset)
        var components = [Float]()
        components.reserveCapacity(source.count * 3)

        for index in 0..<source.count {
            let pointer = base.advanced(by: index * source.stride)
            components.append(pointer.loadUnaligned(as: Float.self))
            components.append(pointer.loadUnaligned(fromByteOffset: 4, as: Float.self))
            components.append(pointer.loadUnaligned(fromByteOffset: 8, as: Float.self))
        }
        return components
    }

    /// Copies the face element's tightly packed UInt32 index triplets.
    private func copyTriangleIndices(of faces: ARGeometryElement) -> [UInt32] {
        let indexCount = faces.count * faces.indexCountPerPrimitive
        let byteCount = indexCount * faces.bytesPerIndex
        var indices = [UInt32](repeating: 0, count: indexCount)
        indices.withUnsafeMutableBytes { destination in
            destination.copyMemory(
                from: UnsafeRawBufferPointer(start: faces.buffer.contents(), count: byteCount)
            )
        }
        return indices
    }

    // MARK: - Stage 2: export (heavy, run off the main actor)

    /// Merges all snapshots into one unified world-space mesh and streams it to
    /// a temporary OBJ file. Call from a background task — this does float math
    /// over every vertex and formats ~1M lines of text.
    func exportOBJ(_ snapshots: [MeshAnchorSnapshot]) throws -> MeshExportResult {
        let startedAt = Date()

        let totalVertices = snapshots.reduce(0) { $0 + $1.vertexCount }
        let totalTriangles = snapshots.reduce(0) { $0 + $1.triangleCount }
        guard totalVertices > 0, totalTriangles > 0 else {
            throw MeshExportError.noGeometry
        }

        let fileManager = FileManager.default
        let fileURL = fileManager.temporaryDirectory
            .appendingPathComponent("mesh-export-\(UUID().uuidString).obj")
        fileManager.createFile(atPath: fileURL.path, contents: nil)
        let handle = try FileHandle(forWritingTo: fileURL)
        defer { try? handle.close() }

        let header = """
        # SiteSureLabs Scanner — LiDAR room scan
        # Units: meters · Coordinate system: right-handed, +Y up (ARKit world space)
        # Vertices: \(totalVertices) · Triangles: \(totalTriangles)

        """
        try handle.write(contentsOf: Data(header.utf8))

        var boundsMin = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
        var boundsMax = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
        var vertexOffset = 0

        // One chunk per anchor: v lines, vn lines, then f lines with indices
        // shifted by the global vertex offset (OBJ ordinals are 1-based and
        // global across the file, so interleaved v/vn/f blocks are valid).
        for snapshot in snapshots {
            var chunk = String()
            chunk.reserveCapacity(snapshot.vertexCount * 60 + snapshot.triangleCount * 36)

            let m = snapshot.transform
            // Mesh-anchor transforms are rigid (rotation + translation, no
            // scale), so the rotation block is the correct normal matrix.
            let rotation = simd_float3x3(
                SIMD3(m.columns.0.x, m.columns.0.y, m.columns.0.z),
                SIMD3(m.columns.1.x, m.columns.1.y, m.columns.1.z),
                SIMD3(m.columns.2.x, m.columns.2.y, m.columns.2.z)
            )

            for i in 0..<snapshot.vertexCount {
                let local = SIMD4<Float>(
                    snapshot.vertices[i * 3],
                    snapshot.vertices[i * 3 + 1],
                    snapshot.vertices[i * 3 + 2],
                    1
                )
                let world = m * local
                boundsMin = simd_min(boundsMin, SIMD3(world.x, world.y, world.z))
                boundsMax = simd_max(boundsMax, SIMD3(world.x, world.y, world.z))
                chunk += String(format: "v %.4f %.4f %.4f\n", world.x, world.y, world.z)
            }

            for i in 0..<snapshot.vertexCount {
                let local = SIMD3<Float>(
                    snapshot.normals[i * 3],
                    snapshot.normals[i * 3 + 1],
                    snapshot.normals[i * 3 + 2]
                )
                let world = simd_normalize(rotation * local)
                chunk += String(format: "vn %.3f %.3f %.3f\n", world.x, world.y, world.z)
            }

            for i in 0..<snapshot.triangleCount {
                // +1: OBJ indices are 1-based. Normals are per-vertex, so the
                // normal ordinal always equals the vertex ordinal (v//vn).
                let a = Int(snapshot.indices[i * 3]) + vertexOffset + 1
                let b = Int(snapshot.indices[i * 3 + 1]) + vertexOffset + 1
                let c = Int(snapshot.indices[i * 3 + 2]) + vertexOffset + 1
                chunk += "f \(a)//\(a) \(b)//\(b) \(c)//\(c)\n"
            }

            vertexOffset += snapshot.vertexCount
            try handle.write(contentsOf: Data(chunk.utf8))
        }

        try handle.close()

        let attributes = try fileManager.attributesOfItem(atPath: fileURL.path)
        let fileSize = (attributes[.size] as? Int64) ?? 0

        return MeshExportResult(
            temporaryFileURL: fileURL,
            vertexCount: totalVertices,
            triangleCount: totalTriangles,
            fileSizeBytes: fileSize,
            duration: Date().timeIntervalSince(startedAt),
            boundingBoxSize: simd_max(boundsMax - boundsMin, SIMD3<Float>(repeating: 0))
        )
    }
}
