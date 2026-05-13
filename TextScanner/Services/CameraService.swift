//
//  CameraService.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import AVFoundation
import os

final class CameraService: NSObject, @unchecked Sendable {

    let captureSession = AVCaptureSession()

    nonisolated(unsafe) var onFrameCaptured: ((CVPixelBuffer) -> Void)?
    nonisolated(unsafe) var onSessionConfigured: (([ZoomLevel], ZoomLevel?) -> Void)?

    private var currentDevice: AVCaptureDevice?
    private let videoOutput = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "com.textscanner.camera.session")
    private let videoOutputQueue = DispatchQueue(label: "com.textscanner.camera.videoOutput")
    private let processingLock = OSAllocatedUnfairLock(initialState: false)

    nonisolated override init() {
        super.init()
    }

    nonisolated func start() {
        sessionQueue.async { [weak self] in
            self?.configureSession()
            self?.captureSession.startRunning()
        }
    }

    nonisolated func stop() {
        sessionQueue.async { [weak self] in
            self?.captureSession.stopRunning()
        }
    }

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

    // must call this after processing or frames will stop coming
    nonisolated func frameProcessingComplete() {
        processingLock.withLock { $0 = false }
    }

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

        // without this Vision gets rotated frames and detection is garbage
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

    // tries triple first, then dual, then falls back to basic wide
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

    // MARK: - Zoom levels

    // figures out what zoom stops the device supports based on physical lenses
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

        // fallback: add a digital 2x if the hardware doesn't have one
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

extension CameraService: AVCaptureVideoDataOutputSampleBufferDelegate {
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
