//
//  CameraPreviewView.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI
import AVFoundation
import CoreMedia

// Displays live camera preview with yellow highlight overlays on detected text.
// Uses AVCaptureVideoPreviewLayer as the backing layer for GPU-accelerated rendering.
struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession
    let recognizedRegions: [RecognizedTextRegion]

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill

        // Set portrait rotation once session starts (connection is nil until then).
        context.coordinator.observation = session.observe(\.isRunning, options: [.new]) { [weak view] _, change in
            guard change.newValue == true else { return }
            DispatchQueue.main.async {
                guard let connection = view?.previewLayer.connection else { return }
                connection.videoRotationAngle = 90
            }
        }

        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        if let connection = uiView.previewLayer.connection {
            connection.videoRotationAngle = 90
        }
        uiView.updateHighlights(recognizedRegions)
    }

    class Coordinator {
        var observation: NSKeyValueObservation?
    }

    // MARK: - PreviewUIView

    // UIView with AVCaptureVideoPreviewLayer as its root layer.
    class PreviewUIView: UIView {
        override class var layerClass: AnyClass {
            AVCaptureVideoPreviewLayer.self
        }

        var previewLayer: AVCaptureVideoPreviewLayer {
            layer as! AVCaptureVideoPreviewLayer
        }

        private var highlightLayers: [CALayer] = []

        // Converts Vision bounding boxes to screen coordinates and draws highlights.
        // Pipeline: flip Y → aspect-fill scale → offset for crop.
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
            // Swapped because video is rotated to portrait.
            let videoW = CGFloat(dims.height)
            let videoH = CGFloat(dims.width)

            let scale = max(viewW / videoW, viewH / videoH)
            let scaledW = videoW * scale
            let scaledH = videoH * scale
            let offsetX = (scaledW - viewW) / 2
            let offsetY = (scaledH - viewH) / 2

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

            let oldLayers = highlightLayers
            highlightLayers = newLayers
            oldLayers.forEach { $0.removeFromSuperlayer() }

            CATransaction.commit()
        }

        // Merges vertically close rects into paragraph-level groups.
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

            return groups.map { $0.insetBy(dx: -4, dy: -3) }
        }
    }
}
