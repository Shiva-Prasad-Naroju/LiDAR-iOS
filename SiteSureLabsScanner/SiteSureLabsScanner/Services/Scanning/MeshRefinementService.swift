//
//  MeshRefinementService.swift
//  SiteSureLabsScanner
//
//  Owns ALL mesh cleanup algorithms. Turns a raw, assembled ARKit mesh into a
//  clean, connected, engineering-grade mesh — deterministically and without
//  moving any real vertex or changing metric scale.
//
//  Pipeline (order matters):
//    1. weld                    — merge near-coincident vertices; stitch anchors
//    2. removeDegenerateTriangles — drop faces welding collapsed to zero area
//    3. removeSmallComponents    — drop small floating islands (union-find)
//    4. recomputeNormals         — even, area-weighted normals on final topology
//
//  Native Swift + simd only. No third-party libraries, no volumetric remeshing.
//

import Foundation
import simd

/// Per-stage statistics, for logging and on-device verification.
nonisolated struct MeshRefinementStats: Sendable {
    var rawVertexCount = 0
    var rawTriangleCount = 0
    var weldedVertexCount = 0
    var afterDegenerateTriangleCount = 0
    var componentsFound = 0
    var componentsKept = 0
    var finalVertexCount = 0
    var finalTriangleCount = 0

    var weldMilliseconds: Double = 0
    var degenerateMilliseconds: Double = 0
    var islandMilliseconds: Double = 0
    var normalsMilliseconds: Double = 0
}

nonisolated struct MeshRefinementService {

    func refine(
        _ mesh: IndexedMesh,
        options: MeshRefinementOptions
    ) -> (mesh: IndexedMesh, stats: MeshRefinementStats) {
        var stats = MeshRefinementStats()
        stats.rawVertexCount = mesh.vertexCount
        stats.rawTriangleCount = mesh.triangleCount

        var working = mesh

        let weldStart = Date()
        working = weld(working, epsilon: options.weldEpsilon)
        stats.weldedVertexCount = working.vertexCount
        stats.weldMilliseconds = Date().timeIntervalSince(weldStart) * 1000

        let degenerateStart = Date()
        working = removeDegenerateTriangles(working, areaEpsilon: options.areaEpsilon)
        stats.afterDegenerateTriangleCount = working.triangleCount
        stats.degenerateMilliseconds = Date().timeIntervalSince(degenerateStart) * 1000

        let islandStart = Date()
        let island = removeSmallComponents(working, options: options)
        working = island.mesh
        stats.componentsFound = island.componentsFound
        stats.componentsKept = island.componentsKept
        stats.islandMilliseconds = Date().timeIntervalSince(islandStart) * 1000

        let normalsStart = Date()
        working = recomputeNormals(working)
        stats.normalsMilliseconds = Date().timeIntervalSince(normalsStart) * 1000

        stats.finalVertexCount = working.vertexCount
        stats.finalTriangleCount = working.triangleCount
        return (working, stats)
    }

    // MARK: - Stage 1: vertex welding

    /// Collapses vertices within `epsilon` to a single representative using a
    /// uniform spatial-hash grid (cell size = epsilon) with a 3×3×3 neighbor
    /// search. The representative keeps an ORIGINAL measured position — no
    /// averaging — so positions and metric scale are preserved.
    private func weld(_ mesh: IndexedMesh, epsilon: Float) -> IndexedMesh {
        guard epsilon > 0, !mesh.positions.isEmpty else { return mesh }
        let inverseCell = 1 / epsilon

        var cellRepresentatives = [SIMD3<Int32>: [UInt32]]()
        cellRepresentatives.reserveCapacity(mesh.positions.count)
        var newPositions = [SIMD3<Float>]()
        newPositions.reserveCapacity(mesh.positions.count)
        var remap = [UInt32](repeating: 0, count: mesh.positions.count)

        for (oldIndex, position) in mesh.positions.enumerated() {
            let cell = SIMD3<Int32>(
                Int32((position.x * inverseCell).rounded(.down)),
                Int32((position.y * inverseCell).rounded(.down)),
                Int32((position.z * inverseCell).rounded(.down))
            )

            var matched: UInt32?
            search: for dx in -1...1 {
                for dy in -1...1 {
                    for dz in -1...1 {
                        let neighbor = SIMD3<Int32>(cell.x + Int32(dx),
                                                    cell.y + Int32(dy),
                                                    cell.z + Int32(dz))
                        guard let candidates = cellRepresentatives[neighbor] else { continue }
                        for candidate in candidates
                        where simd_distance(newPositions[Int(candidate)], position) <= epsilon {
                            matched = candidate
                            break search
                        }
                    }
                }
            }

            if let matched {
                remap[oldIndex] = matched
            } else {
                let newIndex = UInt32(newPositions.count)
                newPositions.append(position)
                cellRepresentatives[cell, default: []].append(newIndex)
                remap[oldIndex] = newIndex
            }
        }

        let newIndices = mesh.indices.map { remap[Int($0)] }
        // Normals are recomputed in the final stage; carry placeholders sized to
        // the welded vertex set.
        let placeholderNormals = [SIMD3<Float>](repeating: .zero, count: newPositions.count)
        return IndexedMesh(positions: newPositions, normals: placeholderNormals, indices: newIndices)
    }

    // MARK: - Stage 2: degenerate triangle removal

    /// Drops triangles that welding collapsed (repeated index) or that have
    /// near-zero area. Conservative: nothing else is removed, so no holes.
    private func removeDegenerateTriangles(_ mesh: IndexedMesh, areaEpsilon: Float) -> IndexedMesh {
        var kept = [UInt32]()
        kept.reserveCapacity(mesh.indices.count)

        var t = 0
        while t < mesh.indices.count {
            let ia = mesh.indices[t]
            let ib = mesh.indices[t + 1]
            let ic = mesh.indices[t + 2]
            t += 3

            if ia == ib || ib == ic || ia == ic { continue }

            let a = mesh.positions[Int(ia)]
            let b = mesh.positions[Int(ib)]
            let c = mesh.positions[Int(ic)]
            let area = 0.5 * simd_length(simd_cross(b - a, c - a))
            if area <= areaEpsilon { continue }

            kept.append(ia)
            kept.append(ib)
            kept.append(ic)
        }

        return IndexedMesh(positions: mesh.positions, normals: mesh.normals, indices: kept)
    }

    // MARK: - Stage 3: isolated island removal

    /// Removes small disconnected components (floating fragments) using a
    /// union-find over the welded topology, keeping the largest component plus
    /// any component large enough by absolute or relative surface area.
    private func removeSmallComponents(
        _ mesh: IndexedMesh,
        options: MeshRefinementOptions
    ) -> (mesh: IndexedMesh, componentsFound: Int, componentsKept: Int) {
        let vertexCount = mesh.positions.count
        guard vertexCount > 0, !mesh.indices.isEmpty else {
            return (mesh, 0, 0)
        }

        var unionFind = UnionFind(count: vertexCount)
        forEachTriangle(mesh) { ia, ib, ic in
            unionFind.union(ia, ib)
            unionFind.union(ia, ic)
        }

        var areaByRoot = [Int: Float]()
        forEachTriangle(mesh) { ia, ib, ic in
            let a = mesh.positions[ia], b = mesh.positions[ib], c = mesh.positions[ic]
            let area = 0.5 * simd_length(simd_cross(b - a, c - a))
            areaByRoot[unionFind.find(ia), default: 0] += area
        }

        let componentsFound = areaByRoot.count
        guard let largest = areaByRoot.max(by: { $0.value < $1.value }), largest.value > 0 else {
            return (mesh, componentsFound, 0)
        }
        let threshold = min(options.minComponentArea, options.minComponentFraction * largest.value)

        var keptRoots = Set<Int>()
        for (root, area) in areaByRoot where area >= threshold || root == largest.key {
            keptRoots.insert(root)
        }

        // Rebuild, compacting to only the vertices used by surviving triangles.
        var remap = [Int32](repeating: -1, count: vertexCount)
        var newPositions = [SIMD3<Float>]()
        var newIndices = [UInt32]()

        func appendRemapped(_ old: Int) {
            if remap[old] < 0 {
                remap[old] = Int32(newPositions.count)
                newPositions.append(mesh.positions[old])
            }
            newIndices.append(UInt32(remap[old]))
        }

        forEachTriangle(mesh) { ia, ib, ic in
            guard keptRoots.contains(unionFind.find(ia)) else { return }
            appendRemapped(ia)
            appendRemapped(ib)
            appendRemapped(ic)
        }

        let placeholderNormals = [SIMD3<Float>](repeating: .zero, count: newPositions.count)
        let cleaned = IndexedMesh(positions: newPositions, normals: placeholderNormals, indices: newIndices)
        return (cleaned, componentsFound, keptRoots.count)
    }

    // MARK: - Stage 4: normal recomputation

    /// Recomputes area-weighted vertex normals from the final geometry. Uses the
    /// unnormalized face cross-product so each face contributes proportionally to
    /// its area. Positions are untouched — geometry (and thus edges) is preserved.
    private func recomputeNormals(_ mesh: IndexedMesh) -> IndexedMesh {
        var normals = [SIMD3<Float>](repeating: .zero, count: mesh.positions.count)

        forEachTriangle(mesh) { ia, ib, ic in
            let a = mesh.positions[ia], b = mesh.positions[ib], c = mesh.positions[ic]
            let faceNormal = simd_cross(b - a, c - a)
            normals[ia] += faceNormal
            normals[ib] += faceNormal
            normals[ic] += faceNormal
        }

        for i in normals.indices {
            let length = simd_length(normals[i])
            normals[i] = length > 1e-12 ? normals[i] / length : SIMD3<Float>(0, 1, 0)
        }

        return IndexedMesh(positions: mesh.positions, normals: normals, indices: mesh.indices)
    }

    // MARK: - Helpers

    private func forEachTriangle(_ mesh: IndexedMesh, _ body: (Int, Int, Int) -> Void) {
        var t = 0
        while t < mesh.indices.count {
            body(Int(mesh.indices[t]), Int(mesh.indices[t + 1]), Int(mesh.indices[t + 2]))
            t += 3
        }
    }
}

/// Disjoint-set with path compression and union-by-size. Iterative (no
/// recursion), near-linear, deterministic.
private nonisolated struct UnionFind {
    private var parent: [Int]
    private var size: [Int]

    init(count: Int) {
        parent = Array(0..<count)
        size = [Int](repeating: 1, count: count)
    }

    mutating func find(_ x: Int) -> Int {
        var root = x
        while parent[root] != root { root = parent[root] }
        var current = x
        while parent[current] != root {
            let next = parent[current]
            parent[current] = root
            current = next
        }
        return root
    }

    mutating func union(_ a: Int, _ b: Int) {
        let rootA = find(a)
        let rootB = find(b)
        guard rootA != rootB else { return }
        if size[rootA] < size[rootB] {
            parent[rootA] = rootB
            size[rootB] += size[rootA]
        } else {
            parent[rootB] = rootA
            size[rootA] += size[rootB]
        }
    }
}
