//
//  VisionTextRecognitionService.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import Foundation
import Vision

// Text recognition using Apple's Vision framework.
// Runs on a dedicated queue to avoid blocking main thread or cooperative pool.
final class VisionTextRecognitionService: TextRecognitionService, @unchecked Sendable {

    private let recognitionQueue = DispatchQueue(
        label: "com.textscanner.recognition",
        qos: .userInitiated
    )

    nonisolated func recognize(in pixelBuffer: CVPixelBuffer, languages: [String], languageCorrection: Bool = false) async -> [RecognizedTextRegion] {
        await withCheckedContinuation { continuation in
            recognitionQueue.async {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = languageCorrection
                if !languages.isEmpty {
                    request.recognitionLanguages = languages
                }

                // Video output is already rotated to portrait — no orientation hint needed.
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
