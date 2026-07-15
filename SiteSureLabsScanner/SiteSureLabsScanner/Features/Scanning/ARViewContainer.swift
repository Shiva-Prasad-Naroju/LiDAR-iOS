//
//  ARViewContainer.swift
//  SiteSureLabsScanner
//
//  Bridges RealityKit's ARView into SwiftUI. It creates the single ARView (and
//  therefore the single ARSession) and hands that session to ARSessionService
//  to configure and run. Rendering lives here; session/ARKit logic lives in the
//  service.
//
//  The reconstruction mesh is visualized using ARKit/RealityKit's built-in
//  scene-understanding renderer (`.showSceneUnderstanding`). For an MVP scanning
//  preview this is Apple's recommended approach: it draws the live mesh as a
//  classified wireframe with no geometry parsing or custom entity work.
//

import SwiftUI
import RealityKit
import ARKit

struct ARViewContainer: UIViewRepresentable {
    let sessionService: ARSessionService

    func makeUIView(context: Context) -> ARView {
        // `automaticallyConfigureSession: false` so the ARView does not run a
        // configuration of its own — the service is the single source of truth
        // for how the session is configured and started.
        let arView = ARView(
            frame: .zero,
            cameraMode: .ar,
            automaticallyConfigureSession: false
        )

        // Visualize the LiDAR reconstruction mesh using the built-in
        // scene-understanding renderer (a classified wireframe overlay).
        arView.debugOptions.insert(.showSceneUnderstanding)

        // Hand the ARView's session (the one and only session) to the service.
        sessionService.start(session: arView.session)

        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        // Nothing to update — the session is driven entirely by the service.
    }
}
