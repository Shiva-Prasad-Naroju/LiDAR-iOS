//
//  SiteSelectionStepIndicator.swift
//  SiteSureLabsScanner
//
//  Lightweight workflow progress for the scan location step.
//

import SwiftUI

struct SiteSelectionStepIndicator: View {
    let currentStep: Int
    let totalSteps: Int

    var body: some View {
        HStack(spacing: 8) {
            Text("Step \(currentStep) of \(totalSteps)")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)

            Spacer(minLength: 0)

            HStack(spacing: 4) {
                ForEach(1...totalSteps, id: \.self) { step in
                    Capsule()
                        .fill(step <= currentStep ? Color.accentColor : Color(.tertiaryLabel))
                        .frame(width: step == currentStep ? 20 : 8, height: 4)
                        .animation(.easeInOut(duration: 0.25), value: currentStep)
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Step \(currentStep) of \(totalSteps)")
    }
}

#Preview {
    SiteSelectionStepIndicator(currentStep: 1, totalSteps: 4)
        .padding()
}
