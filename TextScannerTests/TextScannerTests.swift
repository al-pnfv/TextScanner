//
//  TextScannerTests.swift
//  TextScannerTests
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import Testing
import Foundation
import CoreVideo
@testable import TextScanner

// MARK: - Mock

// Returns preset regions; no camera hardware needed.
final class MockTextRecognitionService: TextRecognitionService, @unchecked Sendable {
    var regionsToReturn: [RecognizedTextRegion] = []

    nonisolated func recognize(in pixelBuffer: CVPixelBuffer, languages: [String], languageCorrection: Bool) async -> [RecognizedTextRegion] {
        regionsToReturn
    }
}

// MARK: - TextSize Tests

// Verifies character count → size category boundaries.
struct TextSizeTests {

    @Test func smallText() {
        #expect(TextSize.from(characterCount: 0) == .small)
        #expect(TextSize.from(characterCount: 49) == .small)
    }

    @Test func mediumText() {
        #expect(TextSize.from(characterCount: 50) == .medium)
        #expect(TextSize.from(characterCount: 199) == .medium)
    }

    @Test func largeText() {
        #expect(TextSize.from(characterCount: 200) == .large)
        #expect(TextSize.from(characterCount: 10000) == .large)
    }
}

// MARK: - RecognitionLanguage Tests

// Verifies language codes, display names, and case count.
struct RecognitionLanguageTests {

    @Test func languageCodes() {
        #expect(RecognitionLanguage.english.visionLanguageCode == "en-US")
        #expect(RecognitionLanguage.russian.visionLanguageCode == "ru-RU")
        #expect(RecognitionLanguage.french.visionLanguageCode == "fr-FR")
    }

    @Test func allCasesCount() {
        #expect(RecognitionLanguage.allCases.count == 3)
    }

    @Test func displayNames() {
        #expect(RecognitionLanguage.english.displayName == "English")
        #expect(RecognitionLanguage.russian.displayName == "Russian")
        #expect(RecognitionLanguage.french.displayName == "French")
    }
}

// MARK: - Text Similarity Tests

// Tests character-level similarity algorithm used in multi-frame merge.
@MainActor
struct TextSimilarityTests {

    @Test func identicalStrings() {
        let result = CameraViewModel.textSimilarity("Hello World", "Hello World")
        #expect(result == 1.0)
    }

    @Test func caseInsensitive() {
        let result = CameraViewModel.textSimilarity("HELLO", "hello")
        #expect(result == 1.0)
    }

    @Test func similarStrings() {
        let result = CameraViewModel.textSimilarity("Hello World", "Hello Worid")
        #expect(result > 0.8)
    }

    @Test func differentStrings() {
        let result = CameraViewModel.textSimilarity("Hello", "ZZZZZ")
        #expect(result < 0.3)
    }

    @Test func emptyStrings() {
        #expect(CameraViewModel.textSimilarity("", "Hello") == 0)
        #expect(CameraViewModel.textSimilarity("Hello", "") == 0)
        #expect(CameraViewModel.textSimilarity("", "") == 0)
    }
}

// MARK: - Multi-Frame Merge Tests

// Tests deduplication: IoU grouping, confidence selection, noise filtering, sort order.
@MainActor
struct MergeFramesTests {

    // Helper to create a region with given text, position, and confidence.
    private func region(_ text: String, x: CGFloat, y: CGFloat, confidence: Float) -> RecognizedTextRegion {
        RecognizedTextRegion(
            text: text,
            boundingBox: CGRect(x: x, y: y, width: 0.5, height: 0.05),
            confidence: confidence
        )
    }

    @Test func keepsHighestConfidence() {
        let frames: [[RecognizedTextRegion]] = [
            [region("Hello World", x: 0.1, y: 0.5, confidence: 0.7)],
            [region("Hello World", x: 0.1, y: 0.5, confidence: 0.95)],
            [region("Hello World", x: 0.1, y: 0.5, confidence: 0.8)],
        ]
        let merged = CameraViewModel.mergeFrames(frames)
        #expect(merged.count == 1)
        #expect(merged[0].confidence == 0.95)
    }

    @Test func filtersNoise() {
        let stable = region("Hello World", x: 0.1, y: 0.5, confidence: 0.9)
        let noise = region("xkcd random", x: 0.1, y: 0.1, confidence: 0.3)
        let frames: [[RecognizedTextRegion]] = [
            [stable, noise],
            [stable],
            [stable],
        ]
        let merged = CameraViewModel.mergeFrames(frames)
        #expect(merged.count == 1)
        #expect(merged[0].text == "Hello World")
    }

    @Test func mergesByTextSimilarity() {
        let frames: [[RecognizedTextRegion]] = [
            [region("Hello World", x: 0.1, y: 0.5, confidence: 0.7)],
            [region("Hello Worid", x: 0.15, y: 0.52, confidence: 0.6)],
            [region("Hello World", x: 0.12, y: 0.49, confidence: 0.95)],
        ]
        let merged = CameraViewModel.mergeFrames(frames)
        #expect(merged.count == 1)
        #expect(merged[0].text == "Hello World")
        #expect(merged[0].confidence == 0.95)
    }

    @Test func keepsDistinctLines() {
        let line1 = region("First line", x: 0.1, y: 0.8, confidence: 0.9)
        let line2 = region("Second line", x: 0.1, y: 0.4, confidence: 0.9)
        let frames: [[RecognizedTextRegion]] = [
            [line1, line2],
            [line1, line2],
            [line1, line2],
        ]
        let merged = CameraViewModel.mergeFrames(frames)
        #expect(merged.count == 2)
    }

    @Test func emptyFrames() {
        let merged = CameraViewModel.mergeFrames([])
        #expect(merged.isEmpty)
    }

    @Test func sortedTopToBottom() {
        let top = region("Top", x: 0.1, y: 0.9, confidence: 0.9)
        let bottom = region("Bottom", x: 0.1, y: 0.1, confidence: 0.9)
        let frames: [[RecognizedTextRegion]] = [
            [bottom, top],
            [bottom, top],
            [bottom, top],
        ]
        let merged = CameraViewModel.mergeFrames(frames)
        #expect(merged.count == 2)
        #expect(merged[0].text == "Top")
        #expect(merged[1].text == "Bottom")
    }
}

// MARK: - CameraViewModel Tests

// Tests dependency injection and capture guard logic using mock service.
@MainActor
struct CameraViewModelTests {

    @Test func mockServiceIsInjectable() {
        let mock = MockTextRecognitionService()
        let _ = CameraViewModel(
            cameraService: CameraService(),
            textRecognitionService: mock
        )
    }

    @Test func captureTextRequiresRegions() {
        let mock = MockTextRecognitionService()
        let vm = CameraViewModel(
            cameraService: CameraService(),
            textRecognitionService: mock
        )
        vm.captureText()
        #expect(vm.isCapturing == false)
        #expect(vm.showCapturedSheet == false)
    }
}

// MARK: - ScanRecord Tests

// Tests SwiftData model initialization and default date.
struct ScanRecordTests {

    @Test func initSetsProperties() {
        let record = ScanRecord(text: "Test", language: "English", textSize: .medium)
        #expect(record.text == "Test")
        #expect(record.language == "English")
        #expect(record.textSize == .medium)
    }

    @Test func defaultDate() {
        let before = Date.now
        let record = ScanRecord(text: "Test", language: "English", textSize: .small)
        let after = Date.now
        #expect(record.savedAt >= before)
        #expect(record.savedAt <= after)
    }
}
