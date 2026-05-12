//
//  CameraViewModel.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import AVFoundation
import Observation

/// View model managing the camera scanning screen.
///
/// Coordinates between the camera service and text recognition engine,
/// handles camera permissions, and publishes UI state for the view layer.
///
/// Architecture:
/// - Owns a CameraService for camera hardware control
/// - Owns a TextRecognitionService (protocol) for swappable text detection
/// - Publishes all UI-relevant state as @Observable properties
/// - Runs on @MainActor to ensure safe UI state updates
@Observable
@MainActor
final class CameraViewModel {

    // MARK: - Permission State

    /// Represents the current state of camera access authorization.
    enum PermissionState {
        /// The user has not yet been asked for camera access.
        case notDetermined
        /// Camera access has been granted by the user.
        case granted
        /// Camera access was denied or restricted by the user or system.
        case denied
    }

    // MARK: - Published UI State

    /// Current camera permission state, drives the permission/camera view switch.
    private(set) var permissionState: PermissionState = .notDetermined

    /// Text regions currently detected in the camera frame.
    /// Updated each time text recognition completes on a new frame.
    private(set) var recognizedRegions: [RecognizedTextRegion] = []

    /// Whether any text is currently detected in the camera frame.
    /// Drives the capture button's active/inactive state.
    private(set) var hasDetectedText = false

    /// Available camera zoom levels for the current device hardware.
    /// Populated when the camera session finishes configuration.
    private(set) var availableZoomLevels: [ZoomLevel] = []

    /// The currently active zoom level, highlighted in the zoom control UI.
    private(set) var currentZoomLevel: ZoomLevel?

    /// The text captured when the user taps the capture button.
    private(set) var capturedText: String = ""

    /// Controls presentation of the captured text sheet.
    var showCapturedSheet = false

    /// The selected recognition languages, persisted in UserDefaults.
    /// Empty set means auto-detect.
    var selectedLanguages: Set<RecognitionLanguage> = [] {
        didSet {
            let raw = selectedLanguages.map(\.rawValue)
            UserDefaults.standard.set(raw, forKey: "selectedLanguages")
        }
    }

    // MARK: - Services

    /// Camera capture service providing live preview and video frames.
    /// Exposed as read-only so the view can access the capture session for preview.
    let cameraService: CameraService

    /// Swappable text recognition engine (defaults to Vision framework).
    @ObservationIgnored private let textRecognitionService: TextRecognitionService

    /// Timestamp of the last non-empty recognition result, used for temporal smoothing.
    @ObservationIgnored private var lastDetectionTime: ContinuousClock.Instant?

    // MARK: - Initialization

    /// Creates a new CameraViewModel with injectable services.
    ///
    /// - Parameters:
    ///   - cameraService: Camera hardware manager. Defaults to a new CameraService instance.
    ///   - textRecognitionService: Text recognition engine. Defaults to VisionTextRecognitionService.
    init(
        cameraService: CameraService = CameraService(),
        textRecognitionService: TextRecognitionService = VisionTextRecognitionService()
    ) {
        self.cameraService = cameraService
        self.textRecognitionService = textRecognitionService
        if let saved = UserDefaults.standard.stringArray(forKey: "selectedLanguages") {
            self.selectedLanguages = Set(saved.compactMap { RecognitionLanguage(rawValue: $0) })
        }
        setupCameraCallbacks()
    }

    // MARK: - Permission Management

    /// Checks the current camera authorization status and updates `permissionState`.
    ///
    /// Call this on view appear and when the app returns to the foreground
    /// (the user may have changed permissions in Settings).
    func checkPermission() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            permissionState = .granted
        case .notDetermined:
            permissionState = .notDetermined
        case .denied, .restricted:
            permissionState = .denied
        @unknown default:
            permissionState = .denied
        }
    }

    /// Requests camera access from the user via the system permission dialog.
    ///
    /// Updates `permissionState` with the user's response.
    /// If already determined, this has no effect (the system dialog won't show again).
    func requestPermission() async {
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        permissionState = granted ? .granted : .denied
    }

    // MARK: - Camera Lifecycle

    /// Configures and starts the camera session.
    ///
    /// Should be called after camera permission is granted. Sets up the capture
    /// pipeline, starts video frame delivery, and populates zoom levels.
    func startCamera() {
        cameraService.start()
    }

    /// Stops the camera session and releases hardware resources.
    ///
    /// Call when the camera view disappears or the app enters the background.
    func stopCamera() {
        cameraService.stop()
    }

    // MARK: - Zoom Control

    /// Changes the camera zoom to the specified level with smooth animation.
    ///
    /// Updates the UI state immediately and sends the zoom command to the camera
    /// service, which applies it asynchronously with a hardware-accelerated ramp.
    ///
    /// - Parameter level: The target zoom level from `availableZoomLevels`.
    func setZoomLevel(_ level: ZoomLevel) {
        currentZoomLevel = level
        cameraService.setZoom(level.zoomFactor)
    }

    // MARK: - Text Capture

    /// Joins the currently recognized text regions into a single string
    /// and presents the captured text sheet.
    func captureText() {
        guard !recognizedRegions.isEmpty else { return }
        capturedText = recognizedRegions
            .map(\.text)
            .joined(separator: "\n")
        showCapturedSheet = true
    }

    // MARK: - Private Setup

    /// Wires up callbacks between the camera service and this view model.
    ///
    /// Sets up two callback chains:
    /// 1. Session configuration → populates zoom levels on the main thread
    /// 2. Frame capture → runs text recognition → updates UI state
    ///
    /// Frame processing is throttled by CameraService's built-in lock:
    /// only one frame is processed at a time. After recognition completes,
    /// `frameProcessingComplete()` is called to allow the next frame through.
    private func setupCameraCallbacks() {
        // Called on the main thread when the camera session finishes configuration.
        // Receives the device's available zoom levels and recommended default.
        cameraService.onSessionConfigured = { [weak self] levels, defaultLevel in
            guard let self else { return }
            self.availableZoomLevels = levels
            self.currentZoomLevel = defaultLevel
        }

        // Called on the video output queue for each captured frame (throttled).
        // Creates a Task to run recognition and update UI on the main actor.
        cameraService.onFrameCaptured = { [weak self] pixelBuffer in
            guard let self else { return }
            Task { @MainActor in
                let languages = self.selectedLanguages.map(\.visionLanguageCode)
                let regions = await self.textRecognitionService.recognize(in: pixelBuffer, languages: languages)

                if !regions.isEmpty {
                    self.lastDetectionTime = .now
                    self.recognizedRegions = regions
                    self.hasDetectedText = true
                } else if let last = self.lastDetectionTime,
                          ContinuousClock.now - last > .milliseconds(300) {
                    self.recognizedRegions = []
                    self.hasDetectedText = false
                }
                // else: keep previous highlights during brief detection gaps

                self.cameraService.frameProcessingComplete()
            }
        }
    }
}
