//
//  IndexedMesh.swift
//  SiteSureLabsScanner
//
//  The unified, indexed triangle mesh in ARKit world space (meters, +Y up) that
//  the assembly, refinement, and OBJ-writing stages pass between them. SIMD3
//  arrays (rather than packed [Float]) keep the geometry math legible; the
//  ARMeshAnchor snapshots stay packed for their memcpy and are unpacked once
//  during assembly.
//

import simd

nonisolated struct IndexedMesh: Sendable {
    var positions: [SIMD3<Float>]
    var normals: [SIMD3<Float>]
    var indices: [UInt32]

    var vertexCount: Int { positions.count }
    var triangleCount: Int { indices.count / 3 }

    /// World-space extents (width × height × depth, meters). Used to assert the
    /// refinement pipeline never changes scale.
    var boundingBoxSize: SIMD3<Float> {
        guard let first = positions.first else { return .zero }
        var lo = first
        var hi = first
        for position in positions {
            lo = simd_min(lo, position)
            hi = simd_max(hi, position)
        }
        return hi - lo
    }
}
