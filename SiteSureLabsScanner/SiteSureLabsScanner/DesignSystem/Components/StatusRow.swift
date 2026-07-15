import SwiftUI

/// A single device-readiness row: a category glyph, a label, and a trailing
/// status indicator (green check when available, red cross when not).
///
/// Reusable wherever a boolean readiness needs to be shown in a list.
struct StatusRow: View {
    let systemImage: String
    let title: String
    let isAvailable: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .foregroundStyle(.secondary)
                .frame(width: 24)

            Text(title)

            Spacer(minLength: 8)

            Image(systemName: isAvailable ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(isAvailable ? .green : .red)
                .accessibilityLabel(isAvailable ? "Available" : "Unavailable")
        }
    }
}

#Preview {
    VStack(spacing: 14) {
        StatusRow(systemImage: "camera.fill", title: "Camera", isAvailable: true)
        StatusRow(systemImage: "cube.transparent", title: "LiDAR Sensor", isAvailable: false)
    }
    .padding()
}
