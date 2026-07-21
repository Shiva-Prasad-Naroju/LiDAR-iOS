//
//  ReadyToScanView.swift
//  SiteSureLabsScanner
//
//  Pre-scan confirmation screen: chosen location, a live device-capability
//  check, and the primary action.
//
//  Milestone 7: when the device is supported (button enabled) AND camera
//  permission is granted, tapping "Start LiDAR Scan" now navigates to
//  ScanningView. A denied permission still shows the Settings explanation.
//

import SwiftUI
import UIKit

struct ReadyToScanView: View {
    let project: String
    let tower: String
    let floor: String
    let room: String

    @Environment(\.endScanWorkflow) private var endScanWorkflow

    // Detected once when the screen is created — cheap, read-only queries; no
    // permission prompt and no ARSession. No ViewModel or DI: the view owns
    // its state directly.
    @State private var capabilities = DeviceCapabilityService().detectCapabilities()

    // Drives navigation into scanning once permission is granted.
    @State private var isScanning = false
    // Drives the "permission required" explanation when access is denied.
    @State private var showsPermissionDeniedAlert = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                InfoCard(title: "Scan Location") {
                    VStack(spacing: 0) {
                        locationRow("Project", project)
                        Divider()
                        locationRow("Tower", tower)
                        Divider()
                        locationRow("Floor", floor)
                        Divider()
                        locationRow("Room", room)
                    }
                }

                InfoCard(title: "Device Status") {
                    VStack(spacing: 14) {
                        StatusRow(systemImage: "camera.fill",
                                  title: "Camera",
                                  isAvailable: capabilities.isCameraAvailable)
                        StatusRow(systemImage: "cube.transparent",
                                  title: "LiDAR Sensor",
                                  isAvailable: capabilities.isLiDARSupported)
                        StatusRow(systemImage: "arkit",
                                  title: "ARKit",
                                  isAvailable: capabilities.isARKitSupported)
                        StatusRow(systemImage: "gearshape.fill",
                                  title: "iOS Version",
                                  isAvailable: capabilities.isOSVersionSupported)
                    }
                }

                if !capabilities.supportsLiDARScanning {
                    unsupportedMessage
                }

                PrimaryActionButton(
                    title: "Start LiDAR Scan",
                    subtitle: "Begin capturing this room in 3D",
                    systemImage: "cube.transparent"
                ) {
                    Task { await handleStartScan() }
                }
                .disabled(!capabilities.supportsLiDARScanning)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Ready to Scan")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    endScanWorkflow?()
                } label: {
                    Image(systemName: "house")
                        .fontWeight(.medium)
                }
                .accessibilityLabel("Go to Home")
            }
        }
        .navigationDestination(isPresented: $isScanning) {
            ScanningView(project: project, tower: tower, floor: floor, room: room)
        }
        .alert("Camera Access Required", isPresented: $showsPermissionDeniedAlert) {
            Button("Open Settings") { openAppSettings() }
            Button("Not Now", role: .cancel) { }
        } message: {
            Text("SiteSureLabs needs camera access to scan rooms in 3D. Enable camera access in Settings to continue.")
        }
    }

    // MARK: - Actions

    /// Requests camera permission; on success navigates to scanning, otherwise
    /// surfaces the Settings explanation. (Device support is already guaranteed
    /// here because the button is disabled on unsupported devices.)
    private func handleStartScan() async {
        switch await CameraPermissionService().requestAccess() {
        case .granted:
            isScanning = true
        case .denied, .notDetermined:
            showsPermissionDeniedAlert = true
        }
    }

    /// Opens this app's page in the system Settings so the user can change a
    /// previously denied permission.
    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    // MARK: - Subviews

    private var unsupportedMessage: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text("This device does not support LiDAR scanning. A LiDAR-equipped iPhone or iPad Pro is required.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 12)
        )
    }

    private func locationRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
        }
        .padding(.vertical, 10)
    }
}

#Preview {
    NavigationStack {
        ReadyToScanView(
            project: "My Home Hyderabad",
            tower: "A",
            floor: "1",
            room: "101"
        )
    }
}
