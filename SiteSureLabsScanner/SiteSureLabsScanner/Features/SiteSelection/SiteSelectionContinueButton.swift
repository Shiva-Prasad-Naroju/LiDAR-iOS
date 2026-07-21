//
//  SiteSelectionContinueButton.swift
//  SiteSureLabsScanner
//
//  Single-line primary action for Scan Location — compact, native feel.
//

import SwiftUI

struct SiteSelectionContinueButton: View {
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text("Continue")
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
                .frame(height: 50)
        }
        .buttonStyle(SiteSelectionContinueButtonStyle())
        .accessibilityLabel("Continue")
        .accessibilityHint("Proceed to device check and scan setup")
    }
}

private struct SiteSelectionContinueButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.accentColor.opacity(isEnabled ? 1 : 0.5))
            )
            .scaleEffect(configuration.isPressed && isEnabled ? 0.98 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

#Preview {
    VStack(spacing: 16) {
        SiteSelectionContinueButton {}
        SiteSelectionContinueButton {}
            .disabled(true)
    }
    .padding()
}
