//
//  ZoomLevel.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import Foundation

/// Represents a discrete camera zoom level corresponding to a physical lens.
/// Each level maps to a specific AVCaptureDevice videoZoomFactor and is displayed
/// as a selectable option in the zoom control UI (e.g., ".5", "1", "2", "3").
struct ZoomLevel: Identifiable, Equatable, Sendable {
    /// Unique identifier for this zoom level (e.g., "ultrawide", "wide", "tele_0").
    let id: String

    /// Display label shown in the zoom control UI (e.g., ".5", "1", "2").
    let displayName: String

    /// The user-facing zoom multiplier (e.g., 0.5, 1, 2, 3).
    let displayFactor: CGFloat

    /// The AVCaptureDevice videoZoomFactor to set on the hardware.
    /// On virtual devices with ultra-wide, 1× maps to the first switch-over
    /// factor (e.g., 2.0), not to hardware 1.0.
    let zoomFactor: CGFloat
}
