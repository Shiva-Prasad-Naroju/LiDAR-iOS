import SwiftUI

/// A large, premium call-to-action button: a leading SF Symbol, a title with a
/// supporting subtitle, and a trailing chevron on a filled accent surface.
///
/// Reusable for any primary action. It respects the SwiftUI environment's
/// `isEnabled`, so callers just apply `.disabled(...)` and the button dims and
/// stops responding automatically.
struct PrimaryActionButton: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: systemImage)
                    .font(.title2.weight(.semibold))
                    .frame(width: 32)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                    Text(subtitle)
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
            .shadow(color: Color.accentColor.opacity(isEnabled ? 0.25 : 0), radius: 12, y: 6)
            .opacity(isEnabled ? 1 : 0.5)
        }
        .buttonStyle(PressableButtonStyle())
    }
}

/// Subtle press feedback (scale + fade) so the button feels responsive.
private struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

#Preview {
    VStack(spacing: 16) {
        PrimaryActionButton(
            title: "Start LiDAR Scan",
            subtitle: "Capture a new construction space",
            systemImage: "cube.transparent"
        ) {}

        PrimaryActionButton(
            title: "Start LiDAR Scan",
            subtitle: "Capture a new construction space",
            systemImage: "cube.transparent"
        ) {}
        .disabled(true)
    }
    .padding()
}
