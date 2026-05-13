//
//  AppColors.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 13/05/2026.
//

import SwiftUI
import UIKit

// App-wide custom colors used across buttons, overlays, and highlights.
extension Color {
    // Amber accent for capture button, circle buttons, and language auto pill.
    static let amber = Color(red: 1.0, green: 0.82, blue: 0.28)
}

extension UIColor {
    // Yellow tint for camera preview text highlight overlays.
    static let highlight = UIColor(red: 1.0, green: 0.92, blue: 0.23, alpha: 1.0)
}
