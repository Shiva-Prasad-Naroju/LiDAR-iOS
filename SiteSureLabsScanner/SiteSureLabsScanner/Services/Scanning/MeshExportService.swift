//
//  MeshExportService.swift
//  SiteSureLabsScanner
//
//  Owns ARMeshAnchor geometry extraction, unified-mesh assembly, and OBJ
//  writing. Cleanup algorithms live in MeshRefinementService; this service
//  orchestrates the pipeline and does the file I/O.
//
//  Two stages, safe under the project's MainActor-by-default isolation:
//
//    1. `snapshots(from:)` — main actor, while the paused session's anchors are
//       stable. Copies each anchor's Metal buffers into Sendable value types.
//       ARKit types never cross an isolation boundary.
//
//    2. `exportOBJ(_:)` — nonisolated, run OFF the main actor (Task.detached).
//       Assembles one world-space mesh → refines it (weld/degenerate/island/
//       normals) → streams a Wavefront OBJ to a temporary file.
//
//  OBJ is used because it is standard, trivially writable as text, and opens
//  directly in Blender/MeshLab/CloudCompare.
//

import ARKit

/// A Sendable, ARKit-free copy of one ARMeshAnchor's geometry.
/// Vertices/normals are packed [x, y, z, x, y, z, …] in anchor-local space.
nonisolated struct MeshAnchorSnapshot: Sendable {
    let id: UUID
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
    /// Refined (final) counts written to the file.
    let vertexCount: Int
    let triangleCount: Int
    /// Raw counts before refinement (assembled, pre-cleanup).
    let rawVertexCount: Int
    let rawTriangleCount: Int
    let fileSizeBytes: Int64
    let duration: TimeInterval
    /// World-space extents (meters) of the refined mesh. Validation only.
    let boundingBoxSize: SIMD3<Float>
    /// World-space extents of the raw mesh — must match `boundingBoxSize` within
    /// epsilon (proves refinement did not change scale).
    let rawBoundingBoxSize: SIMD3<Float>
    let refinementStats: MeshRefinementStats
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
            id: anchor.identifier,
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

    // MARK: - Stage 2: assemble → refine → write (heavy, run off the main actor)

    func exportOBJ(_ snapshots: [MeshAnchorSnapshot]) throws -> MeshExportResult {
        let startedAt = Date()

        let rawMesh = assemble(snapshots)
        guard rawMesh.vertexCount > 0, rawMesh.triangleCount > 0 else {
            throw MeshExportError.noGeometry
        }
        let rawBounds = rawMesh.boundingBoxSize

        let refinement = MeshRefinementService().refine(rawMesh, options: .default)
        let mesh = refinement.mesh
        guard mesh.vertexCount > 0, mesh.triangleCount > 0 else {
            throw MeshExportError.noGeometry
        }

        let fileURL = try writeOBJ(mesh)
        let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let fileSize = (attributes[.size] as? Int64) ?? 0

        return MeshExportResult(
            temporaryFileURL: fileURL,
            vertexCount: mesh.vertexCount,
            triangleCount: mesh.triangleCount,
            rawVertexCount: rawMesh.vertexCount,
            rawTriangleCount: rawMesh.triangleCount,
            fileSizeBytes: fileSize,
            duration: Date().timeIntervalSince(startedAt),
            boundingBoxSize: mesh.boundingBoxSize,
            rawBoundingBoxSize: rawBounds,
            refinementStats: refinement.stats
        )
    }

    /// Transforms every anchor's geometry into one unified world-space mesh.
    /// Anchors are sorted by identifier first so vertex ordering — and therefore
    /// the whole refinement — is deterministic regardless of ARKit's anchor order.
    func assemble(_ snapshots: [MeshAnchorSnapshot]) -> IndexedMesh {
        let sorted = snapshots.sorted { $0.id.uuidString < $1.id.uuidString }

        var positions = [SIMD3<Float>]()
        var normals = [SIMD3<Float>]()
        var indices = [UInt32]()
        positions.reserveCapacity(sorted.reduce(0) { $0 + $1.vertexCount })
        indices.reserveCapacity(sorted.reduce(0) { $0 + $1.indices.count })

        var vertexOffset: UInt32 = 0
        for snapshot in sorted {
            let m = snapshot.transform
            // Rigid transform (rotation + translation, no scale) → the rotation
            // block is the correct normal matrix.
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
                positions.append(SIMD3(world.x, world.y, world.z))

                let localNormal = SIMD3<Float>(
                    snapshot.normals[i * 3],
                    snapshot.normals[i * 3 + 1],
                    snapshot.normals[i * 3 + 2]
                )
                normals.append(simd_normalize(rotation * localNormal))
            }

            for index in snapshot.indices {
                indices.append(index + vertexOffset)
            }
            vertexOffset += UInt32(snapshot.vertexCount)
        }

        return IndexedMesh(positions: positions, normals: normals, indices: indices)
    }

    /// Streams a unified mesh to a temporary OBJ file: all `v`, then all `vn`,
    /// then all `f` (global 1-based ordinals). Written in bounded chunks so the
    /// full text never sits in memory at once.
    private func writeOBJ(_ mesh: IndexedMesh) throws -> URL {
        let fileManager = FileManager.default
        let fileURL = fileManager.temporaryDirectory
            .appendingPathComponent("mesh-export-\(UUID().uuidString).obj")
        fileManager.createFile(atPath: fileURL.path, contents: nil)
        let handle = try FileHandle(forWritingTo: fileURL)
        defer { try? handle.close() }

        let header = """
        # SiteSureLabs Scanner — LiDAR room scan (refined)
        # Units: meters · Coordinate system: right-handed, +Y up (ARKit world space)
        # Vertices: \(mesh.vertexCount) · Triangles: \(mesh.triangleCount)

        """
        try handle.write(contentsOf: Data(header.utf8))

        let vertexChunk = 10_000

        var v = 0
        while v < mesh.positions.count {
            let upper = min(v + vertexChunk, mesh.positions.count)
            var chunk = String()
            chunk.reserveCapacity((upper - v) * 28)
            for i in v..<upper {
                let p = mesh.positions[i]
                chunk += String(format: "v %.4f %.4f %.4f\n", p.x, p.y, p.z)
            }
            try handle.write(contentsOf: Data(chunk.utf8))
            v = upper
        }

        var n = 0
        while n < mesh.normals.count {
            let upper = min(n + vertexChunk, mesh.normals.count)
            var chunk = String()
            chunk.reserveCapacity((upper - n) * 24)
            for i in n..<upper {
                let nm = mesh.normals[i]
                chunk += String(format: "vn %.3f %.3f %.3f\n", nm.x, nm.y, nm.z)
            }
            try handle.write(contentsOf: Data(chunk.utf8))
            n = upper
        }

        var t = 0
        while t < mesh.indices.count {
            let upper = min(t + vertexChunk * 3, mesh.indices.count)
            var chunk = String()
            chunk.reserveCapacity((upper - t) / 3 * 30)
            var j = t
            while j < upper {
                let a = mesh.indices[j] + 1
                let b = mesh.indices[j + 1] + 1
                let c = mesh.indices[j + 2] + 1
                chunk += "f \(a)//\(a) \(b)//\(b) \(c)//\(c)\n"
                j += 3
            }
            try handle.write(contentsOf: Data(chunk.utf8))
            t = upper
        }

        try handle.close()
        return fileURL
    }
}
