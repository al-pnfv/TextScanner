//
//  CameraViewModel.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import AVFoundation
import Observation

// Main view model: coordinates camera, text recognition, and UI state.
// Uses injectable TextRecognitionService for testability.
@Observable
@MainActor
final class CameraViewModel {

    // MARK: - Permission State

    enum PermissionState {
        case notDetermined, granted, denied
    }

    // MARK: - UI State

    private(set) var permissionState: PermissionState = .notDetermined
    private(set) var recognizedRegions: [RecognizedTextRegion] = []
    private(set) var hasDetectedText = false
    private(set) var availableZoomLevels: [ZoomLevel] = []
    private(set) var currentZoomLevel: ZoomLevel?
    private(set) var capturedText: String = ""
    var showCapturedSheet = false
    private(set) var isCapturing = false

    // Persisted language selection; empty = auto-detect.
    var selectedLanguages: Set<RecognitionLanguage> = [] {
        didSet {
            let raw = selectedLanguages.map(\.rawValue)
            UserDefaults.standard.set(raw, forKey: "selectedLanguages")
        }
    }

    // MARK: - Services

    let cameraService: CameraService
    @ObservationIgnored private let textRecognitionService: TextRecognitionService
    @ObservationIgnored private var lastDetectionTime: ContinuousClock.Instant?
    @ObservationIgnored private var captureBuffer: [[RecognizedTextRegion]] = []
    @ObservationIgnored private let captureFrameCount = 7

    // MARK: - Init

    init(
        cameraService: CameraService? = nil,
        textRecognitionService: TextRecognitionService? = nil
    ) {
        self.cameraService = cameraService ?? CameraService()
        self.textRecognitionService = textRecognitionService ?? VisionTextRecognitionService()
        if let saved = UserDefaults.standard.stringArray(forKey: "selectedLanguages") {
            self.selectedLanguages = Set(saved.compactMap { RecognitionLanguage(rawValue: $0) })
        }
        setupCameraCallbacks()
    }

    // MARK: - Permissions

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

    func requestPermission() async {
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        permissionState = granted ? .granted : .denied
    }

    // MARK: - Camera Lifecycle

    func startCamera() {
        cameraService.start()
    }

    func stopCamera() {
        cameraService.stop()
    }

    // MARK: - Zoom

    func setZoomLevel(_ level: ZoomLevel) {
        currentZoomLevel = level
        cameraService.setZoom(level.zoomFactor)
    }

    // MARK: - Multi-Frame Capture

    // Starts collecting frames for confidence-boosted capture.
    func captureText() {
        guard !recognizedRegions.isEmpty, !isCapturing else { return }
        captureBuffer = []
        isCapturing = true
    }

    // Merges buffered frames and shows the captured text sheet.
    private func finishCapture() {
        isCapturing = false
        let merged = Self.mergeFrames(captureBuffer)
        captureBuffer = []

        guard !merged.isEmpty else { return }
        capturedText = merged
            .map(\.text)
            .joined(separator: "\n")
        showCapturedSheet = true
    }

    // MARK: - Frame Merge Logic

    // Groups text regions across frames by spatial overlap (IoU) or text similarity.
    // Keeps the highest-confidence version; filters noise (< 2 appearances).
    static func mergeFrames(_ frames: [[RecognizedTextRegion]]) -> [RecognizedTextRegion] {
        var groups: [(best: RecognizedTextRegion, count: Int)] = []

        for frame in frames {
            for region in frame {
                if let idx = groups.firstIndex(where: {
                    iou($0.best.boundingBox, region.boundingBox) > 0.3 ||
                    textSimilarity($0.best.text, region.text) > 0.8
                }) {
                    groups[idx].count += 1
                    if region.confidence > groups[idx].best.confidence {
                        groups[idx].best = region
                    }
                } else {
                    groups.append((best: region, count: 1))
                }
            }
        }

        let minAppearances = max(2, frames.count / 3)
        return groups
            .filter { $0.count >= minAppearances }
            .sorted { $0.best.boundingBox.origin.y > $1.best.boundingBox.origin.y }
            .map(\.best)
    }

    // Intersection over Union for two rectangles.
    private static func iou(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let intersection = a.intersection(b)
        guard !intersection.isNull else { return 0 }
        let intersectionArea = intersection.width * intersection.height
        let unionArea = a.width * a.height + b.width * b.height - intersectionArea
        guard unionArea > 0 else { return 0 }
        return intersectionArea / unionArea
    }

    // Character-level similarity (0–1). Case insensitive.
    static func textSimilarity(_ a: String, _ b: String) -> Double {
        let aLower = a.lowercased()
        let bLower = b.lowercased()
        guard !aLower.isEmpty && !bLower.isEmpty else { return 0 }

        var bChars = Array(bLower)
        var matches = 0
        for char in aLower {
            if let idx = bChars.firstIndex(of: char) {
                matches += 1
                bChars.remove(at: idx)
            }
        }
        return Double(matches) / Double(max(aLower.count, bLower.count))
    }

    // MARK: - Camera Callbacks

    // Wires camera frame delivery to text recognition and UI updates.
    private func setupCameraCallbacks() {
        // Receives zoom levels when session is configured.
        cameraService.onSessionConfigured = { [weak self] levels, defaultLevel in
            guard let self else { return }
            self.availableZoomLevels = levels
            self.currentZoomLevel = defaultLevel
        }

        // Processes each frame: runs recognition, updates UI, buffers during capture.
        cameraService.onFrameCaptured = { [weak self] pixelBuffer in
            guard let self else { return }
            Task { @MainActor in
                let languages = self.selectedLanguages.map(\.visionLanguageCode)
                let useCorrection = self.isCapturing
                let regions = await self.textRecognitionService.recognize(in: pixelBuffer, languages: languages, languageCorrection: useCorrection)

                if !regions.isEmpty {
                    self.lastDetectionTime = .now
                    self.recognizedRegions = regions
                    self.hasDetectedText = true
                } else if let last = self.lastDetectionTime,
                          ContinuousClock.now - last > .milliseconds(300) {
                    self.recognizedRegions = []
                    self.hasDetectedText = false
                }

                // Buffer frames during multi-frame capture.
                if self.isCapturing && !regions.isEmpty {
                    self.captureBuffer.append(regions)
                    if self.captureBuffer.count >= self.captureFrameCount {
                        self.finishCapture()
                    }
                }

                self.cameraService.frameProcessingComplete()
            }
        }
    }
}
