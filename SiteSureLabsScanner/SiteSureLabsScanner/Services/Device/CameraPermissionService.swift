//
//  CameraPermissionService.swift
//  SiteSureLabsScanner
//
//  Owns all camera-permission logic. Views ask it for the current status or to
//  request access and receive a clean domain result — AVFoundation types never
//  leak into the UI. This is only about *permission*; it does not touch ARKit
//  or start any capture session.
//

import AVFoundation

/// The camera-permission state expressed in the app's own terms.
enum CameraPermission: Equatable {
    case notDetermined
    case granted
    case denied
}

struct CameraPermissionService {

    /// The current camera authorization, mapped to our domain enum. Reading it
    /// never prompts the user.
    var currentStatus: CameraPermission {
        map(AVCaptureDevice.authorizationStatus(for: .video))
    }

    /// Requests camera access when the user has not decided yet; otherwise
    /// returns the existing decision without prompting again.
    func requestAccess() async -> CameraPermission {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            return granted ? .granted : .denied
        case let status:
            return map(status)
        }
    }

    private func map(_ status: AVAuthorizationStatus) -> CameraPermission {
        switch status {
        case .authorized:          return .granted
        case .notDetermined:       return .notDetermined
        case .denied, .restricted: return .denied
        @unknown default:          return .denied
        }
    }
}
