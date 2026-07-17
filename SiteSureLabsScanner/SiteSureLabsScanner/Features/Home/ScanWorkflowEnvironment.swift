//
//  ScanWorkflowEnvironment.swift
//  SiteSureLabsScanner
//
//  Lets deep screens (e.g. scan summary after a finished capture) pop the entire
//  scan workflow back to Home without walking the navigation stack manually.
//

import SwiftUI

private struct EndScanWorkflowKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    /// When set by HomeView, calling this dismisses the full scan flow to Home.
    var endScanWorkflow: (() -> Void)? {
        get { self[EndScanWorkflowKey.self] }
        set { self[EndScanWorkflowKey.self] = newValue }
    }
}
