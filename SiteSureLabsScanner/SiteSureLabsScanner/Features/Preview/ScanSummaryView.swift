//
//  ScanSummaryView.swift
//  SiteSureLabsScanner
//
//  Shows a completed scan's details. Reached both from the end of the scan flow
//  and from the library. Presents SavedScan metadata and, when present, the
//  exported mesh file with a system share sheet.
//

import SwiftUI

struct ScanSummaryView: View {
    let scan: SavedScan
    /// When set (end of scan flow), shows **Go to Home** and pops the workflow to Home.
    var onGoHome: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var showsDeleteConfirmation = false

    private var meshFileURL: URL? {
        ScanStorageService().meshFileURL(for: scan)
    }

    private var meshFileExists: Bool {
        guard let meshFileURL else { return false }
        return FileManager.default.fileExists(atPath: meshFileURL.path)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                InfoCard(title: "Location") {
                    VStack(spacing: 0) {
                        detailRow("Project", scan.project)
                        Divider()
                        detailRow("Tower", scan.tower)
                        Divider()
                        detailRow("Floor", scan.floor)
                        Divider()
                        detailRow("Room", scan.room)
                    }
                }

                InfoCard(title: "Scan Details") {
                    VStack(spacing: 0) {
                        detailRow("Mesh Anchors", "\(scan.meshAnchorCount)")
                        Divider()
                        detailRow("Duration", durationText)
                        Divider()
                        detailRow("Captured", scan.createdAt.formatted(date: .abbreviated, time: .shortened))
                    }
                }

                InfoCard(title: "Mesh Export") {
                    if scan.hasMesh, meshFileExists {
                        VStack(spacing: 0) {
                            detailRow("Status", "Exported")
                            Divider()
                            if let vertices = scan.meshVertexCount {
                                detailRow("Vertices", vertices.formatted())
                                Divider()
                            }
                            if let triangles = scan.meshTriangleCount {
                                detailRow("Triangles", triangles.formatted())
                                Divider()
                            }
                            detailRow("File", scan.meshFileName ?? "mesh.obj")
                            if let exportedAt = scan.meshExportedAt {
                                Divider()
                                detailRow(
                                    "Exported",
                                    exportedAt.formatted(date: .abbreviated, time: .shortened)
                                )
                            }
                        }
                    } else {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text(noMeshMessage)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 4)
                    }
                }

                if let onGoHome {
                    PrimaryActionButton(
                        title: "Go to Home",
                        subtitle: "View recent scans and start another capture",
                        systemImage: "house.fill"
                    ) {
                        onGoHome()
                    }
                }

                if let meshFileURL, meshFileExists {
                    ShareLink(item: meshFileURL) {
                        HStack(spacing: 16) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.title2.weight(.semibold))
                                .frame(width: 32)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Share Mesh")
                                    .font(.headline)
                                Text("Export OBJ for Blender, MeshLab, or Files")
                                    .font(.subheadline)
                                    .foregroundStyle(.white.opacity(0.85))
                            }

                            Spacer(minLength: 8)

                            Image(systemName: "chevron.right")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.7))
                        }
                        .foregroundStyle(.white)
                        .padding(.vertical, 18)
                        .padding(.horizontal, 20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 16))
                        .shadow(color: Color.accentColor.opacity(0.25), radius: 12, y: 6)
                    }
                    .buttonStyle(.plain)
                }

                Button(role: .destructive) {
                    showsDeleteConfirmation = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "trash")
                        Text("Delete Scan")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        Color(.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 16)
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Scan Summary")
        .navigationBarTitleDisplayMode(.large)
        .confirmationDialog(
            "Delete this scan?",
            isPresented: $showsDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete Scan", role: .destructive) {
                deleteScan()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This permanently removes the scan details and any exported mesh file.")
        }
    }

    private func deleteScan() {
        try? ScanStorageService().delete(scan)
        dismiss()
    }

    private var durationText: String {
        let total = Int(scan.durationSeconds.rounded())
        return String(format: "%dm %02ds", total / 60, total % 60)
    }

    private var noMeshMessage: String {
        if scan.meshAnchorCount == 0 {
            return "No mesh was captured. LiDAR scene reconstruction needs a supported device and enough scanned surface area."
        }
        return "Mesh export did not complete for this scan. Metadata was saved without an OBJ file."
    }

    private func detailRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
        }
        .padding(.vertical, 10)
    }
}

#Preview("With mesh") {
    NavigationStack {
        ScanSummaryView(
            scan: SavedScan(
                id: UUID(),
                project: "My Home Hyderabad",
                tower: "A",
                floor: "1",
                room: "101",
                createdAt: Date(),
                meshAnchorCount: 42,
                totalAdded: 60,
                totalUpdated: 1200,
                totalRemoved: 18,
                durationSeconds: 83,
                meshFileName: "mesh.obj",
                meshVertexCount: 184_320,
                meshTriangleCount: 92_160,
                meshExportedAt: Date()
            )
        )
    }
}

#Preview("Without mesh") {
    NavigationStack {
        ScanSummaryView(
            scan: SavedScan(
                id: UUID(),
                project: "My Home Hyderabad",
                tower: "A",
                floor: "1",
                room: "101",
                createdAt: Date(),
                meshAnchorCount: 0,
                totalAdded: 0,
                totalUpdated: 0,
                totalRemoved: 0,
                durationSeconds: 12
            )
        )
    }
}
