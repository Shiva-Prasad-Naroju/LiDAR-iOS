//
//  SiteSelectionView.swift
//  SiteSureLabsScanner
//
//  Location selection on a single page: Project, Tower, Floor, and Room in a
//  2 × 2 Menu grid. Continue advances to Ready to Scan once all four are set.
//
//  Hierarchy is hardcoded sample data for now. The nested lookup shape is
//  intentional so a future backend response can replace it without changing
//  the selection cascade or validation rules.
//

import SwiftUI

struct SiteSelectionView: View {

    // MARK: - Sample hierarchy (backend-ready shape)

    /// Nested site hierarchy: Project → Tower → Floor → [Room].
    private let siteHierarchy: [String: [String: [String: [String]]]] = [
        "My Home Hyderabad": [
            "A": [
                "1": ["101", "102", "103"],
                "2": ["101", "102", "103"]
            ],
            "B": [
                "1": ["101", "102", "103"],
                "2": ["101", "102", "103"]
            ]
        ],
        "My Home Tridasa": [
            "A": [
                "1": ["101", "102", "103"],
                "2": ["101", "102", "103"]
            ],
            "B": [
                "1": ["101", "102", "103"],
                "2": ["101", "102", "103"]
            ]
        ]
    ]

    // MARK: - Selection state

    @State private var project: String?
    @State private var tower: String?
    @State private var floor: String?
    @State private var room: String?
    @State private var showReadyToScan = false

    // MARK: - Derived options

    private var projects: [String] {
        Array(siteHierarchy.keys).sorted()
    }

    private var towers: [String] {
        guard let project, let towerMap = siteHierarchy[project] else { return [] }
        return Array(towerMap.keys).sorted()
    }

    private var floors: [String] {
        guard let project,
              let tower,
              let floorMap = siteHierarchy[project]?[tower]
        else { return [] }
        return Array(floorMap.keys).sorted()
    }

    private var rooms: [String] {
        guard let project, let tower, let floor else { return [] }
        return siteHierarchy[project]?[tower]?[floor] ?? []
    }

    private var hasCompleteLocation: Bool {
        project != nil && tower != nil && floor != nil && room != nil
    }

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                InfoCard(title: "Scan Location") {
                    locationSelectionGrid
                }

                PrimaryActionButton(
                    title: "Continue",
                    subtitle: "Confirm location and check device status",
                    systemImage: "arrow.right.circle"
                ) {
                    showReadyToScan = true
                }
                .disabled(!hasCompleteLocation)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Scan Location")
        .navigationBarTitleDisplayMode(.large)
        .navigationDestination(isPresented: $showReadyToScan) {
            if let project, let tower, let floor, let room {
                ReadyToScanView(
                    project: project,
                    tower: tower,
                    floor: floor,
                    room: room
                )
            }
        }
    }

    // MARK: - Location selection (2 × 2)

    private var locationSelectionGrid: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 16),
                GridItem(.flexible(), spacing: 16)
            ],
            spacing: 16
        ) {
            selectionMenu(
                title: "Project",
                selection: project,
                options: projects,
                isEnabled: true
            ) { value in
                project = value
                tower = nil
                floor = nil
                room = nil
            }

            selectionMenu(
                title: "Tower",
                selection: tower,
                options: towers,
                isEnabled: project != nil
            ) { value in
                tower = value
                floor = nil
                room = nil
            }

            selectionMenu(
                title: "Floor",
                selection: floor,
                options: floors,
                isEnabled: tower != nil
            ) { value in
                floor = value
                room = nil
            }

            selectionMenu(
                title: "Room",
                selection: room,
                options: rooms,
                isEnabled: floor != nil
            ) { value in
                room = value
            }
        }
    }

    private func selectionMenu(
        title: String,
        selection: String?,
        options: [String],
        isEnabled: Bool,
        onSelect: @escaping (String) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Menu {
                ForEach(options, id: \.self) { option in
                    Button {
                        onSelect(option)
                    } label: {
                        if selection == option {
                            Label(option, systemImage: "checkmark")
                        } else {
                            Text(option)
                        }
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Text(selection ?? "Select")
                        .fontWeight(selection == nil ? .regular : .medium)
                        .foregroundStyle(selection == nil ? .tertiary : .primary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    Color(.tertiarySystemFill),
                    in: RoundedRectangle(cornerRadius: 10)
                )
            }
            .disabled(!isEnabled || options.isEmpty)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    NavigationStack {
        SiteSelectionView()
    }
}
