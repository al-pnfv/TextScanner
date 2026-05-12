//
//  ZoomControlView.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI

/// A horizontal zoom level selector styled like the native Camera app.
///
/// Displays available zoom levels (e.g., .5, 1, 2, 3) as tappable buttons
/// inside a pill-shaped semi-transparent background. The selected level is
/// highlighted with a yellow tint and "x" suffix; others are white and smaller.
///
/// The number of buttons adapts to the device's camera hardware:
/// - Single camera (e.g., iPhone SE): just "1"
/// - Dual wide (e.g., iPhone 15): ".5" and "1"
/// - Triple camera (e.g., iPhone 15 Pro): ".5", "1", "2" or "3"
struct ZoomControlView: View {
    /// The available zoom levels to display, ordered by increasing zoom factor.
    let levels: [ZoomLevel]

    /// The currently selected zoom level, highlighted in the UI.
    let currentLevel: ZoomLevel?

    /// Callback invoked when the user taps a zoom level button.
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

    // MARK: - Private Helpers

    /// Creates the label for a single zoom level button.
    ///
    /// Selected level: larger font, yellow color, "x" suffix, circle background
    /// Unselected level: smaller font, white color, no suffix, no background
    ///
    /// - Parameter level: The zoom level to create a label for.
    /// - Returns: A styled view for the zoom level button.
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
