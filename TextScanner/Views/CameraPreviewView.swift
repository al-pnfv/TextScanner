//
//  CameraPreviewView.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI
import AVFoundation
import CoreMedia

/// UIViewRepresentable that displays the live camera preview and text highlight overlays.
///
/// Uses AVCaptureVideoPreviewLayer as the backing layer for efficient GPU-accelerated
/// video rendering. Recognized text regions are drawn as semi-transparent yellow
/// CALayers on top of the preview.
///
/// Coordinate conversion:
/// Vision bounding boxes (normalized, bottom-left origin, landscape) are converted to
/// preview layer coordinates using `layerRectConverted(fromMetadataOutputRect:)`,
/// which accounts for video gravity, rotation, and aspect ratio.
struct CameraPreviewView: UIViewRepresentable {
    /// The capture session providing the live video feed.
    let session: AVCaptureSession

    /// Currently detected text regions to highlight on the preview.
    let recognizedRegions: [RecognizedTextRegion]

    /// Creates the coordinator that manages KVO observation of the session state.
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    /// Creates the preview UIView and configures the camera preview layer.
    ///
    /// - Sets the capture session on the preview layer
    /// - Uses `.resizeAspectFill` video gravity to fill the screen
    /// - Observes the session's `isRunning` state to set portrait rotation
    ///   when the camera connects (the connection isn't available until then)
    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill

        // Observe session start to configure portrait rotation.
        // The preview layer's connection is nil until the session has inputs,
        // so we watch isRunning and set rotation once the connection exists.
        context.coordinator.observation = session.observe(\.isRunning, options: [.new]) { [weak view] _, change in
            guard change.newValue == true else { return }
            DispatchQueue.main.async {
                guard let connection = view?.previewLayer.connection else { return }
                connection.videoRotationAngle = 90
            }
        }

        return view
    }

    /// Updates the preview view when recognized regions change.
    ///
    /// Called by SwiftUI whenever `recognizedRegions` is updated. Ensures the
    /// preview layer rotation is correct and refreshes the highlight overlays.
    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        // Ensure rotation is set (covers cases the KVO observer might miss)
        if let connection = uiView.previewLayer.connection {
            connection.videoRotationAngle = 90
        }
        uiView.updateHighlights(recognizedRegions)
    }

    /// Coordinator managing the KVO observation of the capture session's running state.
    class Coordinator {
        /// KVO observation token for the session's `isRunning` property.
        /// Retained here to keep the observation alive.
        var observation: NSKeyValueObservation?
    }

    // MARK: - PreviewUIView

    /// Custom UIView that uses AVCaptureVideoPreviewLayer as its backing layer.
    ///
    /// By overriding `layerClass`, the view's root layer is the preview layer itself,
    /// which ensures it always matches the view's bounds without manual frame management.
    class PreviewUIView: UIView {
        /// Tells UIKit to use AVCaptureVideoPreviewLayer as the root layer.
        override class var layerClass: AnyClass {
            AVCaptureVideoPreviewLayer.self
        }

        /// Typed accessor for the root layer as an AVCaptureVideoPreviewLayer.
        var previewLayer: AVCaptureVideoPreviewLayer {
            layer as! AVCaptureVideoPreviewLayer
        }

        /// Currently displayed highlight layers, tracked for removal on the next update.
        private var highlightLayers: [CALayer] = []

        /// Updates the yellow highlight overlays to match the current recognized text regions.
        ///
        /// Coordinate conversion pipeline:
        /// 1. Vision bounding box: normalized (0–1), bottom-left origin, portrait
        ///    (portrait because the video output connection is rotated to 90°)
        /// 2. Flip Y axis → normalized (0–1), top-left origin, portrait
        /// 3. Manual aspect-fill scaling → screen coordinates
        ///
        /// Uses manual conversion instead of `layerRectConverted(fromMetadataOutputRect:)`
        /// because that method expects landscape (sensor-native) coordinates.
        ///
        /// - Parameter regions: The text regions to highlight on the preview.
        func updateHighlights(_ regions: [RecognizedTextRegion]) {
            CATransaction.begin()
            CATransaction.setDisableActions(true)

            let viewW = bounds.width
            let viewH = bounds.height
            guard viewW > 0, viewH > 0 else {
                CATransaction.commit()
                return
            }

            guard let input = previewLayer.session?.inputs.first as? AVCaptureDeviceInput else {
                CATransaction.commit()
                return
            }
            let dims = CMVideoFormatDescriptionGetDimensions(
                input.device.activeFormat.formatDescription
            )
            let videoW = CGFloat(dims.height)
            let videoH = CGFloat(dims.width)

            let scale = max(viewW / videoW, viewH / videoH)
            let scaledW = videoW * scale
            let scaledH = videoH * scale
            let offsetX = (scaledW - viewW) / 2
            let offsetY = (scaledH - viewH) / 2

            // Convert all regions to screen rects
            var screenRects: [CGRect] = []
            for region in regions {
                let box = region.boundingBox
                let nx = box.origin.x
                let ny = 1 - box.origin.y - box.height
                let nw = box.width
                let nh = box.height

                let rect = CGRect(
                    x: nx * scaledW - offsetX,
                    y: ny * scaledH - offsetY,
                    width: nw * scaledW,
                    height: nh * scaledH
                )
                guard rect.width > 1, rect.height > 1 else { continue }
                screenRects.append(rect)
            }

            // Merge nearby rects into groups (e.g. paragraph blocks)
            let merged = Self.mergeNearbyRects(screenRects)

            var newLayers: [CALayer] = []
            for rect in merged {
                let highlight = CALayer()
                highlight.frame = rect
                highlight.backgroundColor = UIColor(
                    red: 1.0, green: 0.92, blue: 0.23, alpha: 0.18
                ).cgColor
                highlight.borderColor = UIColor(
                    red: 1.0, green: 0.92, blue: 0.23, alpha: 0.4
                ).cgColor
                highlight.borderWidth = 1.5
                highlight.cornerRadius = 6

                layer.addSublayer(highlight)
                newLayers.append(highlight)
            }

            // Remove old highlights after new ones are already on screen
            let oldLayers = highlightLayers
            highlightLayers = newLayers
            oldLayers.forEach { $0.removeFromSuperlayer() }

            CATransaction.commit()
        }

        /// Merges rects that are vertically close into single encompassing rects.
        /// Sorts by Y, then greedily unions rects whose vertical gap is small
        /// relative to line height.
        private static func mergeNearbyRects(_ rects: [CGRect]) -> [CGRect] {
            guard !rects.isEmpty else { return [] }

            let sorted = rects.sorted { $0.minY < $1.minY }
            var groups: [CGRect] = [sorted[0]]

            for i in 1..<sorted.count {
                let rect = sorted[i]
                let last = groups[groups.count - 1]
                let gap = rect.minY - last.maxY
                let threshold = min(last.height, rect.height) * 0.8

                if gap < threshold {
                    groups[groups.count - 1] = last.union(rect)
                } else {
                    groups.append(rect)
                }
            }

            // Add small padding around each merged group
            return groups.map { $0.insetBy(dx: -4, dy: -3) }
        }
    }
}
