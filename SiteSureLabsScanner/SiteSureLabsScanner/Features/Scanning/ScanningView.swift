//
//  ScanningView.swift
//  SiteSureLabsScanner
//
//  Full-screen live AR camera preview with the reconstruction mesh visualized.
//  A floating "Finish Scan" button stops the session, snapshots the final
//  statistics into a SavedScan, persists it, and navigates to the summary.
//
//  The screen stays passive: ARKit logic lives in ARSessionService, persistence
//  in ScanStorageService. No ViewModel, no DI.
//

import SwiftUI

struct ScanningView: View {
    let project: String
    let tower: String
    let floor: String
    let room: String

    @State private var sessionService = ARSessionService()
    @State private var startedAt = Date()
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
                if sessionService.state == .running {
                    finishButton
                        .padding(.bottom, 32)
                }
            }
            .navigationTitle("Scanning")
            .navigationBarTitleDisplayMode(.inline)
            .onDisappear { sessionService.stop() }
            .navigationDestination(item: $finishedScan) { scan in
                ScanSummaryView(scan: scan)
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

    /// Stops the session (freezing the scan), snapshots the final statistics
    /// into a SavedScan, persists it, then navigates to the summary.
    private func finishScan() {
        sessionService.stop()

        let scan = SavedScan(
            id: UUID(),
            project: project,
            tower: tower,
            floor: floor,
            room: room,
            createdAt: Date(),
            meshAnchorCount: sessionService.meshAnchorCount,
            totalAdded: sessionService.totalAdded,
            totalUpdated: sessionService.totalUpdated,
            totalRemoved: sessionService.totalRemoved,
            durationSeconds: Date().timeIntervalSince(startedAt)
        )

        // Best-effort local save; we still show the summary either way.
        try? ScanStorageService().save(scan)

        finishedScan = scan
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
