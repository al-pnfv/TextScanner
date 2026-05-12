//
//  ScanDetailView.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 13/05/2026.
//

import SwiftUI
import SwiftData

// Detail view for a saved scan: copy, share, delete actions with metadata tags.
struct ScanDetailView: View {
    let record: ScanRecord
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var confirmationMessage: String?
    @State private var selectedText: String?

    private var activeText: String {
        if let selected = selectedText, !selected.isEmpty {
            return selected
        }
        return record.text
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                ActionButton(systemImage: "doc.on.doc", action: copyText)
                Spacer()
                ActionButton(systemImage: "square.and.arrow.up", action: shareText)
                Spacer()
                ActionButton(systemImage: "trash", color: .red, action: deleteRecord)
                Spacer()
                ActionButton(systemImage: "xmark", color: .red) { dismiss() }
            }
            .padding(.horizontal, 32)
            .padding(.top, 16)
            .padding(.bottom, 16)

            // Metadata tags: language, size, date.
            HStack(spacing: 6) {
                TagView(title: record.language, color: .blue)
                TagView(title: record.textSize.rawValue.capitalized, color: .orange)
                TagView(title: record.savedAt.formatted(date: .abbreviated, time: .shortened), color: .green)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 12)

            SelectableTextView(text: record.text, selectedText: $selectedText)
        }
        .lockedSheet()
        .confirmationOverlay(message: $confirmationMessage)
    }

    // MARK: - Actions

    private func copyText() {
        UIPasteboard.general.string = activeText
        showConfirmation("Copied", binding: $confirmationMessage)
    }

    private func shareText() {
        ShareHelper.share(activeText)
    }

    private func deleteRecord() {
        modelContext.delete(record)
        dismiss()
    }
}
