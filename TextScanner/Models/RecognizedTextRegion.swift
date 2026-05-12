//
//  RecognizedTextRegion.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import Foundation

/// Represents a single block of text detected by the text recognition engine.
/// Each region contains the recognized text content, its location in the camera frame,
/// and a confidence score indicating recognition accuracy.
///
/// Bounding box coordinates use the Vision framework convention:
/// - Normalized range 0.0 to 1.0
/// - Origin at the bottom-left corner of the image
/// - Coordinates are in the camera sensor's native (landscape) orientation
struct RecognizedTextRegion: Identifiable, Sendable {
    /// Unique identifier for this text region, used for SwiftUI list rendering.
    let id: UUID

    /// The recognized text content of this region.
    let text: String

    /// The bounding box of the text region in normalized image coordinates (0–1).
    /// Origin is at the bottom-left corner (Vision framework convention).
    let boundingBox: CGRect

    /// The confidence level of the recognition result, ranging from 0.0 (lowest) to 1.0 (highest).
    let confidence: Float

    init(id: UUID = UUID(), text: String, boundingBox: CGRect, confidence: Float) {
        self.id = id
        self.text = text
        self.boundingBox = boundingBox
        self.confidence = confidence
    }
}
