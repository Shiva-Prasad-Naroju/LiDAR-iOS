//
//  MeshRefinementOptions.swift
//  SiteSureLabsScanner
//
//  Deterministic, conservative thresholds for the mesh refinement pipeline.
//  Defaults are chosen to be safe for construction use: below construction
//  tolerance and below ARKit's mesh resolution, biased toward keeping geometry.
//

nonisolated struct MeshRefinementOptions {
    /// Vertices within this distance (meters) collapse to one representative.
    /// 5 mm ≪ ARKit's cm-scale mesh spacing, so distinct structural vertices are
    /// never merged, yet anchor-seam duplicates are.
    var weldEpsilon: Float

    /// Triangles with area (m²) at or below this are treated as degenerate.
    var areaEpsilon: Float

    /// Connected components with surface area (m²) below this are removed…
    var minComponentArea: Float

    /// …unless their area is at least this fraction of the largest component.
    /// (Keep-if-either → the effective floor is min(minComponentArea,
    /// minComponentFraction × largestArea); the largest component is always kept.)
    var minComponentFraction: Float

    static let `default` = MeshRefinementOptions(
        weldEpsilon: 0.005,
        areaEpsilon: 1e-8,
        minComponentArea: 0.05,
        minComponentFraction: 0.02
    )
}
