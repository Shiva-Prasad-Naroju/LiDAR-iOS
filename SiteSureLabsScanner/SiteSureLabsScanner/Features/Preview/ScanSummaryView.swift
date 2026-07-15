//
//  ScanSummaryView.swift
//  SiteSureLabsScanner
//
//  Shows a completed scan's details. Reached both from the end of the scan flow
//  and from the library. Purely presents a SavedScan — no logic, no services.
//

import SwiftUI

struct ScanSummaryView: View {
    let scan: SavedScan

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
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Scan Summary")
        .navigationBarTitleDisplayMode(.large)
    }

    private var durationText: String {
        let total = Int(scan.durationSeconds.rounded())
        return String(format: "%dm %02ds", total / 60, total % 60)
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

#Preview {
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
                durationSeconds: 83
            )
        )
    }
}
