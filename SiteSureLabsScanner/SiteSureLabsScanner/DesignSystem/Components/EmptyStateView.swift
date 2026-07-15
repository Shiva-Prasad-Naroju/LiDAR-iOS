import SwiftUI

/// A centered, card-style empty state: a subtle SF Symbol above a title and a
/// short supporting message.
///
/// Reusable wherever a collection has no content yet, so an empty screen still
/// feels intentional rather than unfinished.
struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Text(title)
                .font(.headline)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .padding(.horizontal, 24)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 16)
        )
    }
}

#Preview {
    EmptyStateView(
        systemImage: "tray",
        title: "No scans available",
        message: "Complete your first scan to see it here."
    )
    .padding()
}
