//
//  HomeView.swift
//  SiteSureLabsScanner
//
//  The application's Home screen. Composition only: it arranges reusable
//  components, owns the entry point into the scan workflow, and now surfaces
//  recently saved scans with a link to the full library.
//

import SwiftUI

struct HomeView: View {
    @State private var startScan = false
    @State private var navigationStackID = UUID()
    @State private var scans: [SavedScan] = []

    private let maxRecent = 3

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 32) {
                    AppHeaderView()
                        .padding(.top, 24)

                    PrimaryActionButton(
                        title: "Start New Scan",
                        subtitle: "Capture a new construction space",
                        systemImage: "camera.viewfinder"
                    ) {
                        startScan = true
                    }

                    recentScansSection

                    Text("Version 1.0 MVP")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .environment(\.endScanWorkflow) {
                startScan = false
                navigationStackID = UUID()
                reloadScans()
            }
            .navigationDestination(isPresented: $startScan) {
                SiteSelectionView()
            }
            .navigationDestination(for: SavedScan.self) { scan in
                ScanSummaryView(scan: scan)
            }
            .onAppear { reloadScans() }
            .onChange(of: startScan) { _, isActive in
                if !isActive { reloadScans() }
            }
        }
        .id(navigationStackID)
    }

    private var recentScansSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent Scans")
                .font(.title2.weight(.semibold))

            if scans.isEmpty {
                EmptyStateView(
                    systemImage: "tray",
                    title: "No scans available",
                    message: "Complete your first scan to see it here."
                )
            } else {
                ForEach(scans.prefix(maxRecent)) { scan in
                    NavigationLink(value: scan) {
                        ScanRow(scan: scan)
                            .padding(12)
                            .background(
                                Color(.secondarySystemGroupedBackground),
                                in: RoundedRectangle(cornerRadius: 12)
                            )
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(role: .destructive) {
                            deleteScan(scan)
                        } label: {
                            Label("Delete Scan", systemImage: "trash")
                        }
                    }
                }

                NavigationLink {
                    LibraryView()
                } label: {
                    HStack {
                        Text("View All Scans")
                        Spacer()
                        Text("\(scans.count)")
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.footnote)
                            .foregroundStyle(.tertiary)
                    }
                    .font(.subheadline.weight(.medium))
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func deleteScan(_ scan: SavedScan) {
        try? ScanStorageService().delete(scan)
        reloadScans()
    }

    private func reloadScans() {
        scans = ScanStorageService().loadAll()
    }
}

#Preview {
    HomeView()
}
