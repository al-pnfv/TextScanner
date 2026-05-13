//
//  TextRecognitionService.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import CoreVideo

protocol TextRecognitionService: AnyObject {
    func recognize(in pixelBuffer: CVPixelBuffer, languages: [String], languageCorrection: Bool) async -> [RecognizedTextRegion]
}
