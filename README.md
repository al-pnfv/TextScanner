# TextScanner

iOS app that uses the camera to detect, capture, and save text in real time using Apple's Vision framework.

## Requirements

- Xcode 16+
- iOS 17.0+
- Physical iPhone (camera not available in Simulator)

## Setup

1. Open `TextScanner.xcodeproj` in Xcode
2. Select your development team in Signing & Capabilities
3. Build and run on a physical device

## Stack

- **UI**: SwiftUI, UIKit (camera preview, text selection)
- **Architecture**: MVVM with `@Observable` and `@MainActor`
- **Camera**: AVFoundation (AVCaptureSession, AVCaptureVideoDataOutput)
- **OCR**: Vision framework (VNRecognizeTextRequest)
- **Persistence**: SwiftData (scan records), UserDefaults (language selection)
- **Language Detection**: NaturalLanguage (NLLanguageRecognizer)
- **Testing**: Swift Testing framework
- **Target**: iOS 17+, iPhone only

## Architecture

MVVM with SwiftUI, SwiftData, and AVFoundation.

```
App/                → Entry point, portrait lock
Models/             → Data types (ScanRecord, RecognizedTextRegion, ZoomLevel, etc.)
Services/           → Camera pipeline, text recognition protocol + Vision implementation
ViewModels/         → CameraViewModel (coordinates camera, recognition, UI state)
Views/              → SwiftUI screens and reusable components
```

### Key Layers

| Layer | Responsibility |
|-------|---------------|
| `CameraService` | AVFoundation session, frame delivery, zoom control |
| `TextRecognitionService` | Protocol for swappable OCR engines |
| `VisionTextRecognitionService` | Vision framework implementation |
| `CameraViewModel` | Coordinates services, manages UI state, multi-frame merge |

## Features

- **Live scanning** — real-time text detection with yellow highlight overlays
- **Multi-frame capture** — collects 7 frames, merges by IoU + text similarity, keeps highest confidence
- **Copy / Share / Save** — captured text actions with native text selection support
- **Scan history** — SwiftData persistence with search, language/size filters, swipe-to-delete
- **Scan detail** — dedicated view for each saved scan with copy, share, delete actions and metadata tags (language, size, date/time)
- **Multi-language** — English, Russian, French with auto-detect; "Multi" tag for mixed-language text
- **Zoom control** — adapts to device hardware (ultra-wide, wide, telephoto)

## Design Decisions

**Multi-frame confidence boosting** — Instead of single-frame capture, the app collects 7 consecutive frames and merges results. Text regions are grouped by spatial overlap (IoU > 0.3) or character similarity (> 80%). Only regions appearing in 2+ frames survive, filtering transient noise. The highest-confidence version of each region is kept.

**Language correction on capture only** — `usesLanguageCorrection` is enabled during the 7-frame capture pass but disabled during live preview. This balances accuracy (correction improves recognition quality) with performance (correction adds latency that would hurt preview smoothness).

**Protocol-based recognition** — `TextRecognitionService` protocol allows the Vision implementation to be swapped for alternatives (ML Kit, Tesseract, custom models) without changing any other code. The view model accepts the service via initializer injection.

**Dedicated queues for Vision** — Recognition runs on a dedicated serial `DispatchQueue` rather than Swift's cooperative thread pool. Vision's `perform()` is synchronous and CPU-heavy; running it on the cooperative pool would starve other async tasks.

**SwiftData over UserDefaults** — Scan records use SwiftData for structured persistence with query/filter support. Language selection uses UserDefaults since it's a simple set of strings.

## Testing

21 unit tests covering core business logic. Run via Xcode (Cmd+U) or:

```
xcodebuild test -scheme TextScanner -destination 'platform=iOS,name=<device>'
```

### Test Coverage

| Test Suite | What it covers |
|-----------|---------------|
| `TextSizeTests` | Character count → size category boundaries |
| `RecognitionLanguageTests` | Vision language codes, display names |
| `TextSimilarityTests` | Character-level similarity edge cases |
| `MergeFramesTests` | Deduplication: IoU grouping, confidence selection, noise filtering, sort order |
| `CameraViewModelTests` | Mock service injection, capture guard logic |
| `ScanRecordTests` | Model initialization, default date |

### Testability

- `MockTextRecognitionService` conforms to the protocol and returns preset results
- `CameraViewModel` accepts injectable services — no camera hardware needed for tests
- Static methods (`mergeFrames`, `textSimilarity`) are directly testable

## Assumptions

- iPhone only, portrait orientation
- Dark mode UI (forced via `.preferredColorScheme(.dark)`)
- Camera permission is requested once; denied users are directed to Settings
- Duplicate detection for saved scans is based on exact text match
- 4K capture preset for maximum recognition quality
