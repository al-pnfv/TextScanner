//
//  RecognitionLanguage.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 13/05/2026.
//

import Foundation

enum RecognitionLanguage: String, CaseIterable, Identifiable, Codable {
    case english = "en"
    case russian = "ru"
    case french = "fr"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .english: return "English"
        case .russian: return "Russian"
        case .french: return "French"
        }
    }

    // maps to what Vision expects (e.g. "en-US")
    var visionLanguageCode: String {
        switch self {
        case .english: return "en-US"
        case .russian: return "ru-RU"
        case .french: return "fr-FR"
        }
    }
}
