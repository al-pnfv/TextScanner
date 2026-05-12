//
//  VisionTextRecognitionService.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import Foundation
import Vision

/// Text recognition implementation using Apple's Vision framework.
///
/// Processes camera frames with VNRecognizeTextRequest to detect and recognize
/// text blocks in real time. Configured for speed over accuracy to maintain
/// smooth camera preview performance:
/// - Recognition level: `.fast` (optimized for real-time use)
/// - Language correction: disabled (reduces latency)
///
/// All recognition work runs on a dedicated background queue to avoid
/// blocking either the main thread or Swift's cooperative thread pool.
final class VisionTextRecognitionService: TextRecognitionService, @unchecked Sendable {

    /// Dedicated serial queue for running Vision text recognition requests.
    /// Keeps heavy image processing off the main thread and cooperative pool.
    private let recognitionQueue = DispatchQueue(
        label: "com.textscanner.recognition",
        qos: .userInitiated
    )

    /// Performs text recognition on a camera frame using VNRecognizeTextRequest.
    ///
    /// The pixel buffer is processed in the camera sensor's native landscape orientation.
    /// An orientation hint of `.right` is provided so Vision can correctly detect
    /// upright text as the user sees it in portrait mode. Bounding box results are
    /// returned in the original landscape coordinate system (Vision convention).
    ///
    /// - Parameter pixelBuffer: The camera frame to analyze.
    /// - Returns: Detected text regions with bounding boxes and confidence scores.
    nonisolated func recognize(in pixelBuffer: CVPixelBuffer, languages: [String], languageCorrection: Bool = false) async -> [RecognizedTextRegion] {
        await withCheckedContinuation { continuation in
            recognitionQueue.async {
                // Create a text recognition request without completion handler.
                // Results are read synchronously from the request after perform() returns.
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = languageCorrection
//                request.minimumTextHeight = 0.05
                if !languages.isEmpty {
                    request.recognitionLanguages = languages
                }

                // The pixel buffer is already rotated to portrait by the video output connection,
                // so no orientation hint is needed — Vision sees the image upright.
                // Bounding boxes are returned in the portrait coordinate system (bottom-left origin).
                let handler = VNImageRequestHandler(
                    cvPixelBuffer: pixelBuffer,
                    options: [:]
                )

                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(returning: [])
                    return
                }

                guard let observations = request.results else {
                    continuation.resume(returning: [])
                    return
                }

                // Convert each observation to our model type, taking the top candidate
                let regions = observations.compactMap { observation -> RecognizedTextRegion? in
                    guard let candidate = observation.topCandidates(1).first else { return nil }
                    return RecognizedTextRegion(
                        text: candidate.string,
                        boundingBox: observation.boundingBox,
                        confidence: candidate.confidence
                    )
                }

                continuation.resume(returning: regions)
            }
        }
    }
}
