//
//  CameraService.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import AVFoundation
import os

// Manages AVFoundation camera pipeline: device selection, session lifecycle,
// frame delivery, and zoom control. Thread-safe via dedicated serial queues.
final class CameraService: NSObject, @unchecked Sendable {

    let captureSession = AVCaptureSession()

    // Called on video queue when a new frame is ready (throttled to one at a time).
    nonisolated(unsafe) var onFrameCaptured: ((CVPixelBuffer) -> Void)?

    // Called on main thread when session is configured with available zoom levels.
    nonisolated(unsafe) var onSessionConfigured: (([ZoomLevel], ZoomLevel?) -> Void)?

    private var currentDevice: AVCaptureDevice?
    private let videoOutput = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "com.textscanner.camera.session")
    private let videoOutputQueue = DispatchQueue(label: "com.textscanner.camera.videoOutput")
    private let processingLock = OSAllocatedUnfairLock(initialState: false)

    nonisolated override init() {
        super.init()
    }

    // MARK: - Session Lifecycle

    // Configures and starts the capture session on a background queue.
    nonisolated func start() {
        sessionQueue.async { [weak self] in
            self?.configureSession()
            self?.captureSession.startRunning()
        }
    }

    // Stops the capture session.
    nonisolated func stop() {
        sessionQueue.async { [weak self] in
            self?.captureSession.stopRunning()
        }
    }

    // MARK: - Zoom

    // Smoothly ramps to the target zoom factor.
    nonisolated func setZoom(_ factor: CGFloat) {
        sessionQueue.async { [weak self] in
            guard let device = self?.currentDevice else { return }
            do {
                try device.lockForConfiguration()
                device.ramp(toVideoZoomFactor: factor, withRate: 8.0)
                device.unlockForConfiguration()
            } catch {}
        }
    }

    // Unlocks frame throttle — must be called after processing each frame.
    nonisolated func frameProcessingComplete() {
        processingLock.withLock { $0 = false }
    }

    // MARK: - Session Configuration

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

        // Rotate output to portrait so Vision sees upright text.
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

    // MARK: - Device Selection

    // Picks the best back camera, preferring multi-lens virtual devices.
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

    // MARK: - Zoom Level Detection

    // Builds user-facing zoom stops from physical lens switch-over factors.
    // 1× = wide lens; ultra-wide = 0.5×; telephoto = 2×/3× etc.
    private static func buildZoomLevels(for device: AVCaptureDevice) -> [ZoomLevel] {
        let switchOvers = device.virtualDeviceSwitchOverVideoZoomFactors
            .map { CGFloat($0.doubleValue) }
        let hasUltraWide = device.constituentDevices
            .contains { $0.deviceType == .builtInUltraWideCamera }

        let referenceFactor: CGFloat = hasUltraWide ? (switchOvers.first ?? 1.0) : 1.0

        var levels: [ZoomLevel] = []

        if hasUltraWide {
            levels.append(ZoomLevel(
                id: "ultrawide",
                displayName: ".5",
                displayFactor: 0.5,
                zoomFactor: device.minAvailableVideoZoomFactor
            ))
        }

        levels.append(ZoomLevel(
            id: "wide",
            displayName: "1",
            displayFactor: 1,
            zoomFactor: referenceFactor
        ))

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

        // Add digital 2× if no optical stop near 2×.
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

private extension CGFloat {
    func rounded(toPlaces places: Int) -> CGFloat {
        let p = pow(10.0, CGFloat(places))
        return (self * p).rounded() / p
    }
}

// MARK: - Frame Delivery

extension CameraService: AVCaptureVideoDataOutputSampleBufferDelegate {
    // Delivers frames one at a time; drops frames while one is being processed.
    nonisolated func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let shouldProcess: Bool = processingLock.withLock { isProcessing in
            if isProcessing { return false }
            isProcessing = true
            return true
        }
        guard shouldProcess else { return }

        onFrameCaptured?(pixelBuffer)
    }
}
