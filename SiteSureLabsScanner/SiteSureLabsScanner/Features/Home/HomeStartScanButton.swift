//
//  HomeStartScanButton.swift
//  SiteSureLabsScanner
//
//  Primary call-to-action on Home. Visually tuned for this screen only;
//  other flows keep using PrimaryActionButton.
//

import SwiftUI

struct HomeStartScanButton: View {
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: "camera.viewfinder")
                    .font(.title.weight(.semibold))
                    .frame(width: 40, height: 40)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Start New Scan")
                        .font(.title3)
                        .fontWeight(.semibold)

                    Text("Capture a new construction space")
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.8))
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.75))
            }
            .foregroundStyle(.white)
            .padding(.vertical, 16)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: Color.accentColor.opacity(isEnabled ? 0.12 : 0), radius: 8, y: 4)
            .opacity(isEnabled ? 1 : 0.5)
        }
        .buttonStyle(HomePrimaryButtonStyle())
        .accessibilityLabel("Start New Scan")
        .accessibilityHint("Capture a new construction space")
    }
}

private struct HomePrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.32, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

#Preview {
    HomeStartScanButton {}
        .padding()
}
