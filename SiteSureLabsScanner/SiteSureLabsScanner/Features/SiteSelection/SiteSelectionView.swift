//
//  SiteSelectionView.swift
//  SiteSureLabsScanner
//
//  Site Selection Workflow (Milestone 3), ending in the Ready-to-Scan screen
//  (Milestone 4).
//
//  Purpose: walk the Project → Tower → Floor → Room user flow. The hierarchy is
//  hardcoded here on purpose. There are deliberately NO models, view models,
//  services, or persistence yet — the selections are plain Strings threaded
//  forward through closure capture. Those abstractions will be introduced in a
//  later milestone, when real data makes them earn their place.
//

import SwiftUI

struct SiteSelectionView: View {
    // Small, hardcoded sample hierarchy — just enough to walk the workflow.
    private let projects = ["My Home Hyderabad", "My Home Tridasa"]
    private let towers = ["A", "B"]
    private let floors = ["1", "2"]
    private let rooms = ["101", "102", "103"]

    var body: some View {
        // Each level pushes the next; the chosen value is captured and carried
        // forward, so the Ready-to-Scan screen receives the full selection.
        SelectionStep(title: "Select Project", options: projects) { project in
            SelectionStep(title: "Select Tower", options: towers) { tower in
                SelectionStep(title: "Select Floor", options: floors) { floor in
                    SelectionStep(title: "Select Room", options: rooms) { room in
                        ReadyToScanView(
                            project: project,
                            tower: tower,
                            floor: floor,
                            room: room
                        )
                    }
                }
            }
        }
    }
}

/// A reusable single step in the workflow: a list of string options, each of
/// which pushes the destination built for that option.
private struct SelectionStep<Destination: View>: View {
    let title: String
    let options: [String]
    @ViewBuilder let destination: (String) -> Destination

    var body: some View {
        List(options, id: \.self) { option in
            NavigationLink {
                destination(option)
            } label: {
                Text(option)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        SiteSelectionView()
    }
}
