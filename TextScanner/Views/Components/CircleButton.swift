//
//  CircleButton.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI

/// A reusable circular button with an SF Symbol icon and translucent background.
///
/// Used for the top toolbar buttons (language selection, scan history).
/// Design: 40x40pt circle with 50% black fill, white icon centered inside.
/// The translucent background ensures readability over the camera preview.
struct CircleButton: View {
    /// The SF Symbol name for the button's icon.
    let systemImage: String

    /// Action invoked when the button is tapped.
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 20, weight: .medium))
                .foregroundColor(.white)
                .frame(width: 50, height: 50)
                .background(
                    Circle()
                        .fill(Color.black.opacity(0.5))
                )
        }
    }
}
