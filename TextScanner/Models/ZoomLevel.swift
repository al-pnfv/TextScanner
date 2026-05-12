//
//  ZoomLevel.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import Foundation

// A discrete camera zoom stop corresponding to a physical or digital lens.
struct ZoomLevel: Identifiable, Equatable, Sendable {
    let id: String           // e.g. "ultrawide", "wide", "tele_0"
    let displayName: String  // e.g. ".5", "1", "2"
    let displayFactor: CGFloat  // user-facing multiplier (0.5, 1, 2, 3)
    let zoomFactor: CGFloat     // AVCaptureDevice videoZoomFactor value
}
