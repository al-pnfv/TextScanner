//
//  TextSize.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import Foundation

// Categorizes captured text by character count for filtering.
enum TextSize: String, Codable, Sendable, CaseIterable {
    case small    // < 50 characters
    case medium   // 50–199 characters
    case large    // 200+ characters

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
