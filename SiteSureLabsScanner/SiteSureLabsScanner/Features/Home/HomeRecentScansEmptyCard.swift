//
//  HomeRecentScansEmptyCard.swift
//  Home-only empty state for the Recent Scans section.
//

import SwiftUI

struct HomeRecentScansEmptyCard: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "archivebox")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Text("No Scans Yet")
                .font(.headline)

            Text("Completed room scans will appear here.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 24)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("No scans yet. Completed room scans will appear here.")
    }
}

#Preview {
    HomeRecentScansEmptyCard()
        .padding()
}
