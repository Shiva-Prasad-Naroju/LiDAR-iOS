//
//  DeviceCapabilityService.swift
//  SiteSureLabsScanner
//
//  Detects whether this device can perform a LiDAR scan.
//
//  Every check here is a READ-ONLY capability query. Importantly, none of them
//  start hardware: no camera-permission prompt is shown, and no ARSession is
//  created. We only ask the frameworks "is this possible?" — the actual camera
//  and ARKit session belong to a later scanning milestone.
//

import ARKit
import AVFoundation
import Foundation

struct DeviceCapabilityService {

    /// The app's minimum supported OS. The build's deployment target already
    /// enforces this, so at runtime it is effectively always true — it is kept
    /// as an explicit check so the capability report is complete and honest.
    private static let minimumOSVersion = OperatingSystemVersion(
        majorVersion: 16, minorVersion: 0, patchVersion: 0
    )

    func detectCapabilities() -> DeviceCapabilities {
        DeviceCapabilities(
            isCameraAvailable: Self.isCameraAvailable,
            isLiDARSupported: Self.isLiDARSupported,
            isARKitSupported: Self.isARKitSupported,
            isOSVersionSupported: Self.isOSVersionSupported
        )
    }

    /// True if a video capture device exists. Enumerating devices does NOT
    /// trigger the camera-permission prompt — that only happens when access is
    /// requested or a session starts.
    private static var isCameraAvailable: Bool {
        AVCaptureDevice.default(for: .video) != nil
    }

    /// The definitive LiDAR gate: only LiDAR-equipped devices support mesh scene
    /// reconstruction. This is a static query and does not run ARKit.
    private static var isLiDARSupported: Bool {
        ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
    }

    /// True if the device supports ARKit world tracking at all.
    private static var isARKitSupported: Bool {
        ARWorldTrackingConfiguration.isSupported
    }

    /// True if the running OS meets the app's minimum.
    private static var isOSVersionSupported: Bool {
        ProcessInfo.processInfo.isOperatingSystemAtLeast(minimumOSVersion)
    }
}
