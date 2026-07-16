//
//  ARSessionService.swift
//  SiteSureLabsScanner
//
//  Owns the AR session lifecycle: configuration, start, stop, and state.
//
//  RealityKit's ARView creates and owns the ARSession (its `session` property
//  is read-only), so this service does NOT create a session of its own. Instead
//  it is handed the single ARView session and becomes its controller — applying
//  the configuration, driving run/pause, and tracking state. This keeps exactly
//  one session and keeps all ARKit configuration logic in one place.
//
//  It observes the resulting ARMeshAnchors only as statistics (counting), and
//  hands the current anchors out at finish time via `currentMeshAnchors()` so
//  MeshExportService can extract their geometry. This service itself never
//  reads geometry and contains no export logic.
//

import ARKit

@Observable
final class ARSessionService {

    enum State: Equatable {
        case initializing
        case running
        case failed(String)
    }

    private(set) var state: State = .initializing

    /// Whether the running configuration has LiDAR scene reconstruction turned
    /// on. False on devices without LiDAR support.
    private(set) var isSceneReconstructionEnabled = false

    // Live mesh-anchor statistics. Counting only — no geometry is inspected.
    private(set) var meshAnchorCount = 0   // currently present (added − removed)
    private(set) var totalAdded = 0        // cumulative
    private(set) var totalUpdated = 0      // cumulative
    private(set) var totalRemoved = 0      // cumulative

    @ObservationIgnored private weak var session: ARSession?
    @ObservationIgnored private let sessionDelegate = SessionDelegate()

    init() {
        sessionDelegate.onRunning = { [weak self] in self?.markRunning() }
        sessionDelegate.onFailure = { [weak self] message in self?.markFailed(message) }
        sessionDelegate.onMeshAnchorsAdded = { [weak self] count in self?.recordAdded(count) }
        sessionDelegate.onMeshAnchorsUpdated = { [weak self] count in self?.recordUpdated(count) }
        sessionDelegate.onMeshAnchorsRemoved = { [weak self] count in self?.recordRemoved(count) }
    }

    /// Takes control of an existing session (created and rendered by the
    /// ARView): sets the delegate and runs a minimal world-tracking config.
    func start(session: ARSession) {
        self.session = session
        session.delegate = sessionDelegate
        resetStatistics()
        state = .initializing

        let configuration = ARWorldTrackingConfiguration()

        // Enable LiDAR scene reconstruction (mesh generation) only when the
        // device supports it. We still do NOT set `planeDetection`,
        // `frameSemantics` (depth), `environmentTexturing`, occlusion, or
        // detection images/objects.
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            configuration.sceneReconstruction = .mesh
            isSceneReconstructionEnabled = true
        } else {
            isSceneReconstructionEnabled = false
        }

        session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
    }

    /// Pauses the session and releases the camera.
    func stop() {
        session?.pause()
    }

    /// The mesh anchors currently tracked by the session, read from the live
    /// frame. Call BEFORE `stop()` — after pausing, a current frame is not
    /// guaranteed to exist.
    func currentMeshAnchors() -> [ARMeshAnchor] {
        session?.currentFrame?.anchors.compactMap { $0 as? ARMeshAnchor } ?? []
    }

    private func markRunning() {
        guard state != .running else { return }
        state = .running
    }

    private func markFailed(_ message: String) {
        state = .failed(message)
    }

    private func recordAdded(_ count: Int) {
        totalAdded += count
        meshAnchorCount += count
    }

    private func recordUpdated(_ count: Int) {
        totalUpdated += count
    }

    private func recordRemoved(_ count: Int) {
        totalRemoved += count
        meshAnchorCount = max(0, meshAnchorCount - count)
    }

    private func resetStatistics() {
        meshAnchorCount = 0
        totalAdded = 0
        totalUpdated = 0
        totalRemoved = 0
    }
}

/// Bridges ARKit's Objective-C delegate callbacks (which may arrive off the
/// main actor) to main-actor closures the service can safely act on.
///
/// For mesh anchors it reports only *how many* were added/updated/removed — it
/// never touches their geometry.
private final class SessionDelegate: NSObject, ARSessionDelegate {
    var onRunning: (@MainActor () -> Void)?
    var onFailure: (@MainActor (String) -> Void)?
    var onMeshAnchorsAdded: (@MainActor (Int) -> Void)?
    var onMeshAnchorsUpdated: (@MainActor (Int) -> Void)?
    var onMeshAnchorsRemoved: (@MainActor (Int) -> Void)?

    /// The first tracking-state change confirms the session is live and
    /// receiving camera data.
    nonisolated func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
        Task { @MainActor in onRunning?() }
    }

    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor in onFailure?(message) }
    }

    nonisolated func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        let count = meshAnchorCount(in: anchors)
        guard count > 0 else { return }
        Task { @MainActor in onMeshAnchorsAdded?(count) }
    }

    nonisolated func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        let count = meshAnchorCount(in: anchors)
        guard count > 0 else { return }
        Task { @MainActor in onMeshAnchorsUpdated?(count) }
    }

    nonisolated func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
        let count = meshAnchorCount(in: anchors)
        guard count > 0 else { return }
        Task { @MainActor in onMeshAnchorsRemoved?(count) }
    }

    /// Counts mesh anchors by type only — deliberately does NOT read geometry.
    private nonisolated func meshAnchorCount(in anchors: [ARAnchor]) -> Int {
        anchors.reduce(0) { $0 + ($1 is ARMeshAnchor ? 1 : 0) }
    }
}
