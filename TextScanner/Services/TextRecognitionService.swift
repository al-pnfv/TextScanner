//
//  TextRecognitionService.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import CoreVideo

/// Protocol defining the interface for text recognition engines.
///
/// This abstraction allows the text recognition implementation to be swapped
/// without changing any other code. The current implementation uses Apple's
/// Vision framework, but conforming types could use alternative engines
/// (e.g., ML Kit, Tesseract, or a custom ML model) in the future.
///
/// Conforming types must be classes (AnyObject) to allow reference-based
/// storage in the view model.
protocol TextRecognitionService: AnyObject {
    /// Performs text recognition on a camera frame.
    ///
    /// This method processes the provided pixel buffer and returns all detected
    /// text blocks with their bounding boxes and confidence scores. The method
    /// runs asynchronously and may perform work on background queues internally.
    ///
    /// - Parameter pixelBuffer: The camera frame pixel buffer to analyze.
    ///   Expected to be in the camera sensor's native (landscape) orientation.
    /// - Returns: An array of recognized text regions found in the frame.
    ///   Returns an empty array if no text is detected or if recognition fails.
    func recognize(in pixelBuffer: CVPixelBuffer, languages: [String], languageCorrection: Bool) async -> [RecognizedTextRegion]
}
