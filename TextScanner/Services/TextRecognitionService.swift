//
//  TextRecognitionService.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import CoreVideo

// Protocol for swappable text recognition engines.
// Default implementation uses Vision; can be replaced with ML Kit, Tesseract, etc.
protocol TextRecognitionService: AnyObject {
    func recognize(in pixelBuffer: CVPixelBuffer, languages: [String], languageCorrection: Bool) async -> [RecognizedTextRegion]
}
