//
//  CaptureButton.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI

/// A custom capture button unique to TextScanner.
///
/// Uses a rounded-square (squircle) shape instead of a circle to visually
/// distinguish it from a camera shutter — this is a text capture button.
///
/// Visual design:
/// - Outer: rounded-square stroke, 70×70, corner radius 20
/// - Inner: rounded-square fill, 54×54, corner radius 14
/// - Active state: inner square glows warm amber, outer ring brightens,
///   and a subtle breathing pulse animation plays continuously
/// - Inactive state: flat white at 30% opacity, no animation
/// - Press effect: spring scale-down to 0.88
///
/// Fully custom — uses a DragGesture for touch handling to avoid
/// any default Button chrome.
struct CaptureButton: View {
    /// Whether the button is interactive.
    /// Driven by whether text is currently detected in the camera frame.
    let isActive: Bool

    /// True while multi-frame capture is in progress.
    var isCapturing: Bool = false

    /// Action invoked when the button is tapped while active.
    let action: () -> Void

    /// Tracks the current press state for the scale animation.
    @State private var isPressed = false

    /// Drives the breathing pulse animation on the inner shape when active.
    @State private var isPulsing = false

    /// The warm amber color used for the active state glow.
    private let accentColor = Color(red: 1.0, green: 0.82, blue: 0.28)

    var body: some View {
        ZStack {
            // Outer rounded-square ring
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(
                    isActive ? accentColor.opacity(0.9) : Color.white.opacity(0.3),
                    lineWidth: 3.5
                )
                .frame(width: 168, height: 67)

            // Inner filled rounded-square
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(
                    isActive
                        ? AnyShapeStyle(accentColor.gradient)
                        : AnyShapeStyle(Color.white.opacity(0.3))
                )
                .frame(width: 149, height: 50)
                .scaleEffect(isActive && isPulsing ? 1.04 : 1.0)

            Text(isCapturing ? "Scanning..." : "Capture")
                .font(.system(size: 19, weight: .heavy, design: .rounded))
                .tracking(0.5)
                .foregroundColor(isActive ? .black.opacity(0.7) : .white.opacity(0.4))
        }
        .scaleEffect(isPressed ? 0.88 : 1.0)
        .shadow(
            color: isActive ? accentColor.opacity(0.4) : .clear,
            radius: isActive ? 12 : 0
        )
        .animation(.spring(response: 0.25, dampingFraction: 0.65), value: isPressed)
        .animation(.easeInOut(duration: 0.3), value: isActive)
        .onChange(of: isActive) { _, active in
            isPulsing = false
            if active {
                withAnimation(
                    .easeInOut(duration: 1.2).repeatForever(autoreverses: true)
                ) {
                    isPulsing = true
                }
            }
        }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard isActive, !isPressed else { return }
                    isPressed = true
                }
                .onEnded { value in
                    guard isActive else { return }
                    isPressed = false
                    let hitArea = CGRect(x: -15, y: -15, width: 198, height: 97)
                    if hitArea.contains(value.location) {
                        action()
                    }
                }
        )
    }
}
