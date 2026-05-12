//
//  TextSize.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import Foundation

/// Categorizes captured text by character count.
/// Used as metadata when saving scan records for later filtering/search.
enum TextSize: String, Codable, Sendable, CaseIterable {
    case small
    case medium
    case large

    /// Determines the text size category from the character count.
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
