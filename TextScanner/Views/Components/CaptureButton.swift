//
//  CaptureButton.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI

// Squircle-shaped capture button with amber glow when active and pulse animation.
// Shows "Scanning..." during multi-frame capture.
struct CaptureButton: View {
    let isActive: Bool
    var isCapturing: Bool = false
    let action: () -> Void

    @State private var isPressed = false
    @State private var isPulsing = false

    private let accentColor = Color(red: 1.0, green: 0.82, blue: 0.28)

    var body: some View {
        ZStack {
            // Outer ring
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(
                    isActive ? accentColor.opacity(0.9) : Color.white.opacity(0.3),
                    lineWidth: 3.5
                )
                .frame(width: 168, height: 67)

            // Inner fill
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
