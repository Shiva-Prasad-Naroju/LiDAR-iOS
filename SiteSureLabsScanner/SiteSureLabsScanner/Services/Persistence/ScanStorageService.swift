//
//  ScanStorageService.swift
//  SiteSureLabsScanner
//
//  Local, offline persistence for completed scans. Each scan is stored as its
//  own folder under Documents:
//
//      Documents/Scans/<uuid>/metadata.json
//      Documents/Scans/<uuid>/mesh.obj        (when a mesh was exported)
//
//  Documents is used because scans are the user's primary work product (they
//  must persist and be backed up). Future files (thumbnails, other formats)
//  drop into the same per-scan folder without structural change.
//
//  Write order is deliberate: the mesh file is moved into place FIRST and
//  metadata.json is written LAST as the commit record. A scan's metadata can
//  therefore never claim a mesh that is not already on disk.
//

import Foundation

struct ScanStorageService {
    private let fileManager = FileManager.default

    /// Persists a scan. If `meshFileURL` is provided, the exported mesh file is
    /// moved into the scan's folder (named `scan.meshFileName`) before the
    /// metadata is written; any failure moving the mesh throws before metadata
    /// exists, so metadata never reports a mesh that isn't there.
    func save(_ scan: SavedScan, meshFileURL: URL? = nil) throws {
        let folder = folderURL(for: scan.id)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)

        if let meshFileURL, let meshFileName = scan.meshFileName {
            let destination = folder.appendingPathComponent(meshFileName)
            if fileManager.fileExists(atPath: destination.path) {
                try fileManager.removeItem(at: destination)
            }
            try fileManager.moveItem(at: meshFileURL, to: destination)
        }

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

    /// Where a scan's mesh file lives on disk, or nil if the scan has no mesh.
    func meshFileURL(for scan: SavedScan) -> URL? {
        guard let meshFileName = scan.meshFileName else { return nil }
        return folderURL(for: scan.id).appendingPathComponent(meshFileName)
    }

    /// Removes a scan's entire folder (metadata + mesh file, if any).
    func delete(_ scan: SavedScan) throws {
        let folder = folderURL(for: scan.id)
        guard fileManager.fileExists(atPath: folder.path) else { return }
        try fileManager.removeItem(at: folder)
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
