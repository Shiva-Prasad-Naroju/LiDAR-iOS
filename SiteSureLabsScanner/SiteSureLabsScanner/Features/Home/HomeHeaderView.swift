//
//  HomeHeaderView.swift
//  SiteSureLabsScanner
//
//  Compact, centered identity block for the Home screen.
//

import SwiftUI

struct HomeHeaderView: View {
    var body: some View {
        VStack(spacing: 18) {
            Image("MyHomeLogo")
                .resizable()
                .renderingMode(.original)
                .scaledToFit()
                .frame(height: 56)
                .accessibilityLabel("My Home logo")

            VStack(spacing: 6) {
                Text("SiteSureLabs Scanner")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)

                Text("Construction Intelligence")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("SiteSureLabs Scanner, Construction Intelligence")
    }
}

#Preview {
    HomeHeaderView()
        .padding()
}
