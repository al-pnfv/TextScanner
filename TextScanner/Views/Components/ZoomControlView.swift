//
//  ZoomControlView.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI

// Horizontal zoom level picker styled like the native Camera app.
// Adapts to device hardware (single, dual, triple camera).
struct ZoomControlView: View {
    let levels: [ZoomLevel]
    let currentLevel: ZoomLevel?
    let onSelect: (ZoomLevel) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(levels) { level in
                Button {
                    onSelect(level)
                } label: {
                    zoomLabel(for: level)
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.35))
        )
        .animation(.easeInOut(duration: 0.2), value: currentLevel?.id)
    }

    // Selected: larger yellow text with "x" suffix; unselected: smaller white text.
    @ViewBuilder
    private func zoomLabel(for level: ZoomLevel) -> some View {
        let isSelected = level.id == currentLevel?.id

        Text(isSelected ? "\(level.displayName)x" : level.displayName)
            .font(.system(
                size: isSelected ? 14 : 11,
                weight: .semibold,
                design: .rounded
            ))
            .foregroundColor(isSelected ? .yellow : .white)
            .frame(width: 36, height: 36)
            .background(
                Circle()
                    .fill(isSelected ? Color.white.opacity(0.2) : Color.clear)
            )
    }
}
