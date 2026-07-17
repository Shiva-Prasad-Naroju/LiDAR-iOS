//
//  SavedScan.swift
//  SiteSureLabsScanner
//
//  A completed scan's persisted record. A plain Codable value type — it is the
//  single model used by persistence, the summary screen, and the library.
//
//  The mesh fields are optional: they are nil when no mesh file was exported,
//  including every scan saved before mesh export existed — which is exactly
//  what keeps old metadata.json files decoding unchanged.
//

import Foundation

struct SavedScan: Identifiable, Codable, Hashable {
    let id: UUID
    let project: String
    let tower: String
    let floor: String
    let room: String
    let createdAt: Date

    // Mesh statistics captured at the moment the scan was finished.
    let meshAnchorCount: Int
    let totalAdded: Int
    let totalUpdated: Int
    let totalRemoved: Int

    let durationSeconds: Double

    // Exported mesh file details — nil when the scan has no mesh on disk.
    let meshFileName: String?
    let meshVertexCount: Int?
    let meshTriangleCount: Int?
    let meshExportedAt: Date?

    // Raw (pre-refinement) counts, for showing the cleanup reduction. Optional
    // so scans saved before mesh refinement decode unchanged.
    let meshRawVertexCount: Int?
    let meshRawTriangleCount: Int?

    /// Derived rather than stored so it can never contradict the filename.
    var hasMesh: Bool { meshFileName != nil }

    init(
        id: UUID,
        project: String,
        tower: String,
        floor: String,
        room: String,
        createdAt: Date,
        meshAnchorCount: Int,
        totalAdded: Int,
        totalUpdated: Int,
        totalRemoved: Int,
        durationSeconds: Double,
        meshFileName: String? = nil,
        meshVertexCount: Int? = nil,
        meshTriangleCount: Int? = nil,
        meshExportedAt: Date? = nil,
        meshRawVertexCount: Int? = nil,
        meshRawTriangleCount: Int? = nil
    ) {
        self.id = id
        self.project = project
        self.tower = tower
        self.floor = floor
        self.room = room
        self.createdAt = createdAt
        self.meshAnchorCount = meshAnchorCount
        self.totalAdded = totalAdded
        self.totalUpdated = totalUpdated
        self.totalRemoved = totalRemoved
        self.durationSeconds = durationSeconds
        self.meshFileName = meshFileName
        self.meshVertexCount = meshVertexCount
        self.meshTriangleCount = meshTriangleCount
        self.meshExportedAt = meshExportedAt
        self.meshRawVertexCount = meshRawVertexCount
        self.meshRawTriangleCount = meshRawTriangleCount
    }
}
