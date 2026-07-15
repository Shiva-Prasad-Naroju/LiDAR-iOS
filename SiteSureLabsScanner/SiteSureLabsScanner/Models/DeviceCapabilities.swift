//
//  DeviceCapabilities.swift
//  SiteSureLabsScanner
//
//  The result of a device-capability check. A plain value type: it holds only
//  the facts, and lets the caller decide how to present them. This is the first
//  model in the app — introduced now because real, varying data finally exists.
//

/// A snapshot of whether this device can perform a LiDAR scan.
struct DeviceCapabilities {
    let isCameraAvailable: Bool
    let isLiDARSupported: Bool
    let isARKitSupported: Bool
    let isOSVersionSupported: Bool

    /// A LiDAR scan is possible only when every prerequisite is met.
    var supportsLiDARScanning: Bool {
        isCameraAvailable && isLiDARSupported && isARKitSupported && isOSVersionSupported
    }
}
