//
//  HomeStatisticsRow.swift
//  SiteSureLabsScanner
//
//  Lightweight placeholder metrics on Home. Values are static until a future
//  analytics milestone wires real data.
//

import SwiftUI

struct HomeStatisticsRow: View {
    var body: some View {
        HStack(spacing: 0) {
            statistic(value: "0", label: "Rooms")
            statistic(value: "0", label: "Scans")
            statistic(value: "0 MB", label: "Storage")
        }
        .padding(.vertical, 16)
        .accessibilityElement(children: .contain)
    }

    private func statistic(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2)
                .fontWeight(.semibold)
                .monospacedDigit()

            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label), \(value)")
    }
}

#Preview {
    HomeStatisticsRow()
        .padding()
}
