import SwiftUI

/// A compact summary row for one saved scan: project, location, date, and mesh
/// anchor count. Content only (no background, no chevron) so it can sit inside a
/// List row or a custom card equally well.
struct ScanRow: View {
    let scan: SavedScan

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "cube.transparent")
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 34)

            VStack(alignment: .leading, spacing: 3) {
                Text(scan.project)
                    .font(.headline)
                    .foregroundStyle(.primary)

                Text("Tower \(scan.tower) · Floor \(scan.floor) · Room \(scan.room)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(scan.createdAt.formatted(date: .abbreviated, time: .shortened))
                    Text("·")
                    Text("\(scan.meshAnchorCount) anchors")
                    if scan.hasMesh {
                        Text("·")
                        Text("Mesh")
                            .fontWeight(.semibold)
                            .foregroundStyle(.tint)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
    }
}

#Preview {
    ScanRow(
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
    .padding()
}
