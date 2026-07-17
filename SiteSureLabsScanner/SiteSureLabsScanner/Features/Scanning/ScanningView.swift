//
//  ScanningView.swift
//  SiteSureLabsScanner
//
//  Full-screen live AR camera preview with the reconstruction mesh visualized.
//
//  Finishing a scan now runs the mesh pipeline: capture the session's mesh
//  anchors → freeze the session → snapshot geometry → export a unified OBJ on
//  a background task → persist mesh + metadata → navigate to the summary.
//
//  The screen stays passive and orchestrates only: geometry extraction lives in
//  MeshExportService, session control in ARSessionService, persistence in
//  ScanStorageService. No ViewModel, no DI.
//

import SwiftUI

struct ScanningView: View {
    let project: String
    let tower: String
    let floor: String
    let room: String

    @Environment(\.endScanWorkflow) private var endScanWorkflow

    @State private var sessionService = ARSessionService()
    @State private var startedAt = Date()
    @State private var isExporting = false
    @State private var finishedScan: SavedScan?

    var body: some View {
        ARViewContainer(sessionService: sessionService)
            .ignoresSafeArea()
            .overlay(alignment: .top) {
                statusOverlay
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
            }
            .overlay(alignment: .bottom) {
                if isExporting {
                    exportingPill
                        .padding(.bottom, 32)
                } else if sessionService.state == .running {
                    finishButton
                        .padding(.bottom, 32)
                }
            }
            .navigationTitle("Scanning")
            .navigationBarTitleDisplayMode(.inline)
            .onDisappear { sessionService.stop() }
            .navigationDestination(item: $finishedScan) { scan in
                ScanSummaryView(scan: scan, onGoHome: endScanWorkflow)
            }
    }

    // MARK: - Finish

    private var finishButton: some View {
        Button(action: finishScan) {
            Label("Finish Scan", systemImage: "checkmark.circle.fill")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.vertical, 16)
                .padding(.horizontal, 28)
                .background(Color.accentColor, in: Capsule())
                .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
    }

    private var exportingPill: some View {
        HStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
                .tint(.white)
            Text("Exporting mesh…")
                .font(.headline)
                .foregroundStyle(.white)
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 28)
        .background(.ultraThinMaterial, in: Capsule())
    }

    /// Freezes the scan and runs the export/persist pipeline, then navigates to
    /// the summary. Mesh anchors must be captured BEFORE stopping the session.
    private func finishScan() {
        guard !isExporting else { return }

        let anchors = sessionService.currentMeshAnchors()
        sessionService.stop()

        // Copy geometry into Sendable snapshots while the paused session's
        // buffers are stable, then leave the heavy work to a background task.
        let snapshots = MeshExportService().snapshots(from: anchors)
        isExporting = true

        let id = UUID()
        let createdAt = Date()
        let duration = createdAt.timeIntervalSince(startedAt)

        Task {
            let scan = await exportAndSave(
                snapshots: snapshots,
                id: id,
                createdAt: createdAt,
                duration: duration
            )
            isExporting = false
            finishedScan = scan
        }
    }

    /// Exports the unified OBJ off the main actor and persists the scan.
    /// On any export/save failure the scan is still saved metadata-only, so the
    /// stored record never claims a mesh that is not on disk.
    private func exportAndSave(
        snapshots: [MeshAnchorSnapshot],
        id: UUID,
        createdAt: Date,
        duration: Double
    ) async -> SavedScan {
        let metadataOnly = makeScan(id: id, createdAt: createdAt, duration: duration, result: nil)

        guard !snapshots.isEmpty else {
            try? ScanStorageService().save(metadataOnly)
            return metadataOnly
        }

        do {
            let result = try await Task.detached(priority: .userInitiated) {
                try MeshExportService().exportOBJ(snapshots)
            }.value

            let scan = makeScan(id: id, createdAt: createdAt, duration: duration, result: result)
            do {
                try ScanStorageService().save(scan, meshFileURL: result.temporaryFileURL)
                logExportSummary(result, anchorCount: snapshots.count, scan: scan)
                return scan
            } catch {
                print("⚠️ Mesh save failed (\(error.localizedDescription)) — saving metadata only.")
            }
        } catch {
            print("⚠️ Mesh export failed (\(error.localizedDescription)) — saving metadata only.")
        }

        try? ScanStorageService().save(metadataOnly)
        return metadataOnly
    }

    private func makeScan(
        id: UUID,
        createdAt: Date,
        duration: Double,
        result: MeshExportResult?
    ) -> SavedScan {
        SavedScan(
            id: id,
            project: project,
            tower: tower,
            floor: floor,
            room: room,
            createdAt: createdAt,
            meshAnchorCount: sessionService.meshAnchorCount,
            totalAdded: sessionService.totalAdded,
            totalUpdated: sessionService.totalUpdated,
            totalRemoved: sessionService.totalRemoved,
            durationSeconds: duration,
            meshFileName: result != nil ? "mesh.obj" : nil,
            meshVertexCount: result?.vertexCount,
            meshTriangleCount: result?.triangleCount,
            meshExportedAt: result != nil ? Date() : nil,
            meshRawVertexCount: result?.rawVertexCount,
            meshRawTriangleCount: result?.rawTriangleCount
        )
    }

    private func logExportSummary(_ result: MeshExportResult, anchorCount: Int, scan: SavedScan) {
        let location = ScanStorageService().meshFileURL(for: scan)?.path ?? "—"
        let size = ByteCountFormatter.string(fromByteCount: result.fileSizeBytes, countStyle: .file)
        let box = result.boundingBoxSize
        let rawBox = result.rawBoundingBoxSize
        let stats = result.refinementStats
        let vertexReduction = percentReduction(from: result.rawVertexCount, to: result.vertexCount)
        let triangleReduction = percentReduction(from: result.rawTriangleCount, to: result.triangleCount)
        print("""
        ───── Mesh Export ─────
        Mesh Anchors: \(anchorCount)
        Vertices: \(result.rawVertexCount.formatted()) → \(result.vertexCount.formatted()) (−\(vertexReduction))
        Triangles: \(result.rawTriangleCount.formatted()) → \(result.triangleCount.formatted()) (−\(triangleReduction))
        Components: \(stats.componentsFound) found, \(stats.componentsKept) kept
        Refine: weld \(ms(stats.weldMilliseconds)) · degenerate \(ms(stats.degenerateMilliseconds)) · island \(ms(stats.islandMilliseconds)) · normals \(ms(stats.normalsMilliseconds))
        Bounding Box: \(boxText(box)) (raw \(boxText(rawBox)))
        OBJ Size: \(size)
        Export Time: \(String(format: "%.2f s", result.duration))
        Save Location: \(location)
        ───────────────────────
        """)
    }

    private func percentReduction(from raw: Int, to refined: Int) -> String {
        guard raw > 0 else { return "0%" }
        return String(format: "%.1f%%", Double(raw - refined) / Double(raw) * 100)
    }

    private func ms(_ value: Double) -> String { String(format: "%.0fms", value) }

    private func boxText(_ box: SIMD3<Float>) -> String {
        String(format: "%.2f × %.2f × %.2f m", box.x, box.y, box.z)
    }

    // MARK: - Status overlay

    private var statusOverlay: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch sessionService.state {
            case .initializing:
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                    Text("Starting AR session…")
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 0)
                }

            case .running:
                statusLine(systemImage: "checkmark.circle.fill",
                           tint: .green,
                           text: "AR Session Running")

                if sessionService.isSceneReconstructionEnabled {
                    statusLine(systemImage: "checkmark.circle.fill",
                               tint: .green,
                               text: "Scene Reconstruction Enabled")
                    meshStats
                } else {
                    statusLine(systemImage: "exclamationmark.triangle.fill",
                               tint: .orange,
                               text: "Scene Reconstruction Unavailable")
                }

            case .failed(let message):
                statusLine(systemImage: "xmark.circle.fill",
                           tint: .red,
                           text: message)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: 520)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var meshStats: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
                .overlay(Color.white.opacity(0.25))

            HStack {
                Text("Mesh Anchors")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(sessionService.meshAnchorCount)")
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
            }

            HStack(spacing: 20) {
                metric("Added", sessionService.totalAdded)
                metric("Updated", sessionService.totalUpdated)
                metric("Removed", sessionService.totalRemoved)
            }
        }
    }

    private func statusLine(systemImage: String, tint: Color, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .foregroundStyle(tint)
            Text(text)
                .font(.subheadline.weight(.semibold))
            Spacer(minLength: 0)
        }
    }

    private func metric(_ label: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.7))
            Text("\(value)")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
    }
}

#Preview {
    NavigationStack {
        ScanningView(project: "My Home Hyderabad", tower: "A", floor: "1", room: "101")
    }
}
