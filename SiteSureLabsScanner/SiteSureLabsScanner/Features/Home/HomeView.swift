//
//  HomeView.swift
//  SiteSureLabsScanner
//
//  The application's Home screen. Composition only: it arranges reusable
//  components, owns the entry point into the scan workflow, and surfaces
//  recently saved scans with a link to the full library.
//

import SwiftUI

struct HomeView: View {
    @State private var startScan = false
    @State private var navigationStackID = UUID()
    @State private var scans: [SavedScan] = []
    @State private var contentAppeared = false

    private let maxRecent = 3

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 32) {
                    HomeHeaderView()

                    HomeStartScanButton {
                        startScan = true
                    }

                    recentScansSection

                    HomeStatisticsRow()

                    Text("Version 1.0")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 16)
                .padding(.top, 32)
                .padding(.bottom, 32)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
                .opacity(contentAppeared ? 1 : 0)
                .offset(y: contentAppeared ? 0 : 16)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $startScan) {
                SiteSelectionView()
            }
            .navigationDestination(for: SavedScan.self) { scan in
                ScanSummaryView(scan: scan)
            }
            .onAppear {
                reloadScans()
                withAnimation(.easeOut(duration: 0.45)) {
                    contentAppeared = true
                }
            }
            .onChange(of: startScan) { _, isActive in
                if !isActive { reloadScans() }
            }
        }
        .environment(\.endScanWorkflow) {
            startScan = false
            navigationStackID = UUID()
            reloadScans()
        }
        .id(navigationStackID)
    }

    private var recentScansSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Recent Scans")
                .font(.title2)
                .fontWeight(.semibold)
                .accessibilityAddTraits(.isHeader)

            if scans.isEmpty {
                HomeRecentScansEmptyCard()
            } else {
                VStack(spacing: 12) {
                    ForEach(scans.prefix(maxRecent)) { scan in
                        NavigationLink(value: scan) {
                            ScanRow(scan: scan)
                                .padding(16)
                                .background(
                                    Color(.secondarySystemGroupedBackground),
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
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
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .font(.body.weight(.medium))
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("View all scans, \(scans.count) total")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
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
