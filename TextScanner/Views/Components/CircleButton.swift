//
//  CircleButton.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI

// Reusable circular toolbar button. Active = black icon on amber; inactive = white on grey.
struct CircleButton: View {
    let systemImage: String
    var isActive: Bool = false
    let action: () -> Void

    private let accentColor = Color(red: 1.0, green: 0.82, blue: 0.28)

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 20, weight: .medium))
                .foregroundColor(isActive ? .black : .white)
                .frame(width: 50, height: 50)
                .background(
                    Circle()
                        .fill(isActive ? accentColor : Color.gray.opacity(0.5))
                )
        }
        .animation(.easeInOut(duration: 0.3), value: isActive)
    }
}
