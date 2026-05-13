//
//  ZoomLevel.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import Foundation

struct ZoomLevel: Identifiable, Equatable, Sendable {
    let id: String
    let displayName: String
    let displayFactor: CGFloat   // what user sees (0.5x, 1x, 2x...)
    let zoomFactor: CGFloat      // actual AVCaptureDevice value
}
