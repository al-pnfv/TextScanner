# TextScanner

Camera-based text scanner for iOS. Points at text, recognizes it in real time via Vision framework, captures with multi-frame confidence boosting.

## Setup

Requires Xcode 16+, iOS 17+, physical iPhone (no Simulator — needs camera).

1. Open `TextScanner.xcodeproj`
2. Set your dev team in Signing & Capabilities
3. Run on device

## What it does

- Live camera preview with yellow highlights over detected text
- Tap capture → collects 7 frames, merges results by spatial overlap (IoU) and text similarity, keeps highest confidence version per region. Regions seen in fewer than 2 frames get filtered as noise
- Copy / share / save captured text, with native text selection
- Scan history stored in SwiftData — search, filter by language or size, swipe to delete
- Each saved scan has a detail page with metadata tags
- Language selection: English, Russian, French, or auto-detect. Selecting a language improves recognition accuracy but doesn't restrict it — Vision will still pick up text in other languages since it doesn't support exclusive filtering. Tags mixed-language scans as "Multi"
- Zoom control that adapts to device hardware (ultra-wide, wide, telephoto)

## How it's built

SwiftUI + MVVM with `@Observable`. Camera pipeline is AVFoundation, OCR is Vision framework, persistence is SwiftData.

Key files:
- `CameraService` — manages AVCaptureSession, frame delivery, zoom
- `TextRecognitionService` — protocol so you can swap Vision for something else
- `VisionTextRecognitionService` — the actual Vision implementation, runs on a dedicated DispatchQueue (Vision's `perform()` is synchronous and blocks, so keeping it off the cooperative pool)
- `CameraViewModel` — ties everything together, handles multi-frame merge logic
- `CapturedTextView` — results sheet with copy/share/save and language detection via NLLanguageRecognizer

Language correction (`usesLanguageCorrection`) is only turned on during capture, not live preview — it improves accuracy but adds latency that would make the preview feel sluggish.

## Tests

21 unit tests using Swift Testing framework. Run with Cmd+U.

Covers: text size boundaries, language codes, text similarity algorithm, multi-frame merge (IoU grouping, confidence selection, noise filtering, sort order), view model injection, scan record model.

`MockTextRecognitionService` conforms to the protocol so tests don't need camera hardware.

## AI Assistance

Used Claude (Anthropic) as a coding assistant during development — mainly for boilerplate generation, refactoring repetitive SwiftUI patterns into shared components, and writing unit test scaffolding. Architecture decisions, feature design, and the overall structure were done independently.
