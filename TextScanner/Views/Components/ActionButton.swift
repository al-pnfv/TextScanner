//
//  ActionButton.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 13/05/2026.
//

import SwiftUI

// Reusable 44pt circle button for sheet toolbars (copy, share, close, delete, etc).
struct ActionButton: View {
    let systemImage: String
    var color: Color = .primary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .background(
                    Circle()
                        .fill(Color(.systemGray5))
                )
        }
    }
}
