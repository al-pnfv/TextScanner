//
//  CameraService.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import AVFoundation
import os

/// Manages the AVFoundation camera capture pipeline for live text scanning.
///
/// Responsibilities:
/// - Selects the best available back camera (preferring multi-lens virtual devices)
/// - Configures and controls the AVCaptureSession lifecycle
/// - Delivers video frames for text recognition via a callback
/// - Handles smooth zoom transitions between physical camera lenses
/// - Detects available zoom levels based on device hardware
///
/// Thread safety:
/// - Session operations (setup, start, stop, zoom) run on a dedicated serial queue
/// - Video frame callbacks arrive on a separate serial queue
/// - Frame processing is throttled with an unfair lock to prevent overload
/// - UI callbacks (onSessionConfigured) are dispatched to the main thread
final class CameraService: NSObject, @unchecked Sendable {

    // MARK: - Public Properties

    /// The capture session powering the camera preview and frame delivery.
    /// Pass this to CameraPreviewView to display the live camera feed.
    let captureSession = AVCaptureSession()

    // MARK: - Callbacks

    /// Called on the video output queue when a new frame is available for processing.
    /// Only fires when the previous frame has finished processing (throttled).
    /// The pixel buffer is in the camera sensor's native landscape orientation.
    nonisolated(unsafe) var onFrameCaptured: ((CVPixelBuffer) -> Void)?

    /// Called on the main thread once the capture session is fully configured.
    /// Provides the detected zoom levels and the recommended default level.
    nonisolated(unsafe) var onSessionConfigured: (([ZoomLevel], ZoomLevel?) -> Void)?

    // MARK: - Private Properties

    /// The currently active capture device, set during session configuration.
    private var currentDevice: AVCaptureDevice?

    /// Video data output for receiving camera frames.
    private let videoOutput = AVCaptureVideoDataOutput()

    /// Serial queue for all capture session operations (setup, start, stop, zoom).
    /// Serializing prevents concurrent session mutations.
    private let sessionQueue = DispatchQueue(label: "com.textscanner.camera.session")

    /// Serial queue for video frame delivery via the sample buffer delegate.
    private let videoOutputQueue = DispatchQueue(label: "com.textscanner.camera.videoOutput")

    /// Lock-protected flag that prevents frame processing overlap.
    /// When true, incoming frames are dropped until the current frame finishes processing.
    private let processingLock = OSAllocatedUnfairLock(initialState: false)

    // MARK: - Session Lifecycle

    /// Configures and starts the camera capture session.
    ///
    /// Call this after camera permission is granted. The method runs asynchronously
    /// on the session queue to avoid blocking the main thread. When configuration
    /// completes, `onSessionConfigured` is called on the main thread with the
    /// detected zoom levels.
    nonisolated func start() {
        sessionQueue.async { [weak self] in
            self?.configureSession()
            self?.captureSession.startRunning()
        }
    }

    /// Stops the camera capture session.
    ///
    /// Call when the camera view disappears to release camera resources.
    /// Safe to call multiple times or when the session is already stopped.
    nonisolated func stop() {
        sessionQueue.async { [weak self] in
            self?.captureSession.stopRunning()
        }
    }

    // MARK: - Zoom Control

    /// Smoothly transitions to the specified zoom factor using hardware-accelerated ramping.
    ///
    /// Uses `ramp(toVideoZoomFactor:withRate:)` to animate the zoom change,
    /// mimicking the native Camera app's smooth zoom behavior between lenses.
    ///
    /// - Parameter factor: The target video zoom factor (e.g., 0.5, 1.0, 2.0).
    nonisolated func setZoom(_ factor: CGFloat) {
        sessionQueue.async { [weak self] in
            guard let device = self?.currentDevice else { return }
            do {
                try device.lockForConfiguration()
                device.ramp(toVideoZoomFactor: factor, withRate: 8.0)
                device.unlockForConfiguration()
            } catch {
                // Lock acquisition failed — skip this zoom change
            }
        }
    }

    /// Resets the frame processing throttle, allowing the next frame to be processed.
    ///
    /// Must be called by the consumer after finishing text recognition on a frame.
    /// Until this is called, all incoming frames are dropped to prevent overload.
    nonisolated func frameProcessingComplete() {
        processingLock.withLock { $0 = false }
    }

    // MARK: - Private: Session Configuration

    /// Configures the full capture pipeline: camera input, video output, and zoom levels.
    /// Must be called on the sessionQueue to ensure thread-safe session mutation.
    private func configureSession() {
        captureSession.beginConfiguration()
        defer { captureSession.commitConfiguration() }

        guard let device = Self.bestBackCamera() else { return }
        currentDevice = device

        guard let input = try? AVCaptureDeviceInput(device: device),
              captureSession.canAddInput(input) else { return }
        captureSession.addInput(input)

        captureSession.sessionPreset = .hd4K3840x2160

        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(self, queue: videoOutputQueue)

        guard captureSession.canAddOutput(videoOutput) else { return }
        captureSession.addOutput(videoOutput)

        if let connection = videoOutput.connection(with: .video) {
            connection.videoRotationAngle = 90
        }

        let levels = Self.buildZoomLevels(for: device)
        let defaultLevel = levels.first

        if let defaultLevel {
            do {
                try device.lockForConfiguration()
                device.videoZoomFactor = defaultLevel.zoomFactor
                device.unlockForConfiguration()
            } catch {}
        }

        DispatchQueue.main.async { [weak self] in
            self?.onSessionConfigured?(levels, defaultLevel)
        }
    }

    // MARK: - Private: Device Selection

    /// Uses a DiscoverySession to find the richest back-camera virtual device.
    /// The discovery session is initialized with device types in priority order;
    /// its `devices` array is sorted accordingly, so the first match wins.
    private static func bestBackCamera() -> AVCaptureDevice? {
        let preferred: [AVCaptureDevice.DeviceType] = [
            .builtInTripleCamera,
            .builtInDualWideCamera,
            .builtInDualCamera,
            .builtInWideAngleCamera
        ]
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: preferred,
            mediaType: .video,
            position: .back
        )
        return discovery.devices.first
    }

    // MARK: - Private: Zoom Level Detection

    /// Computes user-facing zoom stops from the device's physical cameras.
    ///
    /// The reference (1×) is the wide lens. On a virtual device with ultra-wide,
    /// the wide lens sits at the first switch-over factor (e.g., hardware 2.0).
    /// Optical stops above 1× come from remaining switch-over factors, divided
    /// by the reference to get the display value (e.g., 6.0 / 2.0 = 3×).
    /// A digital 2× stop is inserted when the gap between 1× and the next
    /// optical stop is large enough.
    private static func buildZoomLevels(for device: AVCaptureDevice) -> [ZoomLevel] {
        let switchOvers = device.virtualDeviceSwitchOverVideoZoomFactors
            .map { CGFloat($0.doubleValue) }
        let hasUltraWide = device.constituentDevices
            .contains { $0.deviceType == .builtInUltraWideCamera }

        let referenceFactor: CGFloat = hasUltraWide ? (switchOvers.first ?? 1.0) : 1.0

        var levels: [ZoomLevel] = []

        // 0.5× ultra-wide
        if hasUltraWide {
            levels.append(ZoomLevel(
                id: "ultrawide",
                displayName: ".5",
                displayFactor: 0.5,
                zoomFactor: device.minAvailableVideoZoomFactor
            ))
        }

        // 1× wide
        levels.append(ZoomLevel(
            id: "wide",
            displayName: "1",
            displayFactor: 1,
            zoomFactor: referenceFactor
        ))

        // Optical stops above 1× from remaining switch-over factors
        let opticalAbove1x: [CGFloat] = hasUltraWide
            ? Array(switchOvers.dropFirst())
            : switchOvers

        for (index, hw) in opticalAbove1x.enumerated() {
            let display = (hw / referenceFactor).rounded(toPlaces: 1)
            let name = display == display.rounded() ? "\(Int(display))" : String(format: "%.1f", display)
            levels.append(ZoomLevel(
                id: "tele_\(index)",
                displayName: name,
                displayFactor: display,
                zoomFactor: hw
            ))
        }

        // Digital 2× if no optical stop near 2× and the device can reach it
        let hasNear2x = levels.contains { abs($0.displayFactor - 2) < 0.25 }
        let canReach2x = (2 * referenceFactor) <= device.maxAvailableVideoZoomFactor
        if !hasNear2x && canReach2x {
            let stop = ZoomLevel(
                id: "digital_2x",
                displayName: "2",
                displayFactor: 2,
                zoomFactor: 2 * referenceFactor
            )
            let idx = levels.firstIndex { $0.displayFactor > 2 } ?? levels.count
            levels.insert(stop, at: idx)
        }

        return levels
    }
}

// MARK: - CGFloat Rounding Helper

private extension CGFloat {
    func rounded(toPlaces places: Int) -> CGFloat {
        let p = pow(10.0, CGFloat(places))
        return (self * p).rounded() / p
    }
}

// MARK: - AVCaptureVideoDataOutputSampleBufferDelegate

extension CameraService: AVCaptureVideoDataOutputSampleBufferDelegate {
    /// Receives each video frame captured by the camera.
    ///
    /// Extracts the pixel buffer and checks the throttle lock. If no frame is currently
    /// being processed, marks the lock and forwards the buffer to `onFrameCaptured`.
    /// If a frame is already in flight, the incoming frame is silently dropped.
    ///
    /// Called on the videoOutputQueue for every captured frame (typically 30 fps).
    nonisolated func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        // Throttle: only process one frame at a time
        let shouldProcess: Bool = processingLock.withLock { isProcessing in
            if isProcessing { return false }
            isProcessing = true
            return true
        }
        guard shouldProcess else { return }

        onFrameCaptured?(pixelBuffer)
    }
}
