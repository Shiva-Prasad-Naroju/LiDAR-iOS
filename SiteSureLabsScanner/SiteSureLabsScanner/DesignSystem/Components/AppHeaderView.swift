import SwiftUI

/// App identity header: a hero glyph, the product name, and its tagline.
///
/// Self-contained and reusable — it renders the SiteSureLabs identity and can
/// be dropped into any screen that needs it (Home today, others later).
struct AppHeaderView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "cube.transparent")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)

            VStack(spacing: 4) {
                Text("SiteSureLabs Scanner")
                    .font(.largeTitle.weight(.bold))
                    .multilineTextAlignment(.center)

                Text("Construction Intelligence")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    AppHeaderView()
        .padding()
}
