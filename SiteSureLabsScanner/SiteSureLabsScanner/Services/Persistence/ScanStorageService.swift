//
//  ScanStorageService.swift
//  SiteSureLabsScanner
//
//  Local, offline persistence for completed scans. Each scan is stored as its
//  own folder under Documents:
//
//      Documents/Scans/<uuid>/metadata.json
//
//  Documents is used because scans are the user's primary work product (they
//  must persist and be backed up). The folder-per-scan layout keeps the door
//  open for mesh export: a `mesh.usdz` can later be written beside metadata.json
//  with no change to callers or to the SavedScan model.
//
//  Metadata only for now — see the MVP notes: exporting ARMeshAnchor geometry to
//  a standard format is non-trivial (raw Metal buffers → MDLAsset → USDZ, off
//  the main thread), so it is deliberately deferred while the layout stays ready.
//

import Foundation

struct ScanStorageService {
    private let fileManager = FileManager.default

    /// Persists a scan's metadata. Throws on disk failure so callers can react.
    func save(_ scan: SavedScan) throws {
        let folder = folderURL(for: scan.id)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = try encoder.encode(scan)
        try data.write(to: folder.appendingPathComponent("metadata.json"), options: .atomic)
    }

    /// Loads every saved scan, newest first. Returns an empty array if the
    /// store is missing or unreadable rather than throwing.
    func loadAll() -> [SavedScan] {
        guard let folders = try? fileManager.contentsOfDirectory(
            at: scansDirectory,
            includingPropertiesForKeys: nil
        ) else {
            return []
        }

        let scans = folders.compactMap { folder -> SavedScan? in
            let url = folder.appendingPathComponent("metadata.json")
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? decoder.decode(SavedScan.self, from: data)
        }

        return scans.sorted { $0.createdAt > $1.createdAt }
    }

    // MARK: - Paths & coding

    private var scansDirectory: URL {
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("Scans", isDirectory: true)
    }

    private func folderURL(for id: UUID) -> URL {
        scansDirectory.appendingPathComponent(id.uuidString, isDirectory: true)
    }

    private var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    private var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
