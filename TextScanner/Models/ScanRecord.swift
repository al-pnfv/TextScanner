//
//  ScanRecord.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import Foundation
import SwiftData

// Persisted scan record stored with SwiftData.
@Model
final class ScanRecord {
    var text: String
    var language: String
    var textSize: TextSize
    var savedAt: Date

    init(text: String, language: String, textSize: TextSize, savedAt: Date = .now) {
        self.text = text
        self.language = language
        self.textSize = textSize
        self.savedAt = savedAt
    }
}
