//
//  LibraryView.swift
//  SiteSureLabsScanner
//
//  Lists every locally saved scan (newest first). Tapping a scan opens its
//  summary. Loads from ScanStorageService directly — no ViewModel, no DI.
//
//  Relies on the enclosing NavigationStack's `navigationDestination(for:
//  SavedScan.self)` (registered on HomeView) to present the summary.
//

import SwiftUI

struct LibraryView: View {
    @State private var scans: [SavedScan] = []

    var body: some View {
        Group {
            if scans.isEmpty {
                EmptyStateView(
                    systemImage: "tray",
                    title: "No scans yet",
                    message: "Completed scans will appear here."
                )
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.systemGroupedBackground))
            } else {
                List {
                    ForEach(scans) { scan in
                        NavigationLink(value: scan) {
                            ScanRow(scan: scan)
                        }
                    }
                    .onDelete(perform: deleteScans)
                }
            }
        }
        .navigationTitle("Scan Library")
        .navigationBarTitleDisplayMode(.large)
        .onAppear { scans = ScanStorageService().loadAll() }
    }

    private func deleteScans(at offsets: IndexSet) {
        let storage = ScanStorageService()
        for index in offsets {
            try? storage.delete(scans[index])
        }
        scans.remove(atOffsets: offsets)
    }
}

#Preview {
    NavigationStack {
        LibraryView()
    }
}
