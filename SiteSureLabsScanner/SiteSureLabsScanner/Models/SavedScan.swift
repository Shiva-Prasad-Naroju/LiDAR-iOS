//
//  SavedScan.swift
//  SiteSureLabsScanner
//
//  A completed scan's persisted record. A plain Codable value type — it is the
//  single model used by persistence, the summary screen, and the library.
//
//  Mesh geometry is intentionally NOT part of this record yet (see
//  ScanStorageService for why). The per-scan storage folder is structured so a
//  mesh file can be added later without changing this model.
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
}
