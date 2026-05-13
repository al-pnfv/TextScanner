//
//  TextSize.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import Foundation

enum TextSize: String, Codable, Sendable, CaseIterable {
    case small    // < 50 chars
    case medium   // 50-199
    case large    // 200+

    static func from(characterCount: Int) -> TextSize {
        if characterCount < 50 {
            return .small
        } else if characterCount < 200 {
            return .medium
        } else {
            return .large
        }
    }
}
