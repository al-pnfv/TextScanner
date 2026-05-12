//
//  ScanDetailView.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 13/05/2026.
//

import SwiftUI
import SwiftData
import UIKit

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
                actionButton(systemImage: "doc.on.doc", action: copyText)
                Spacer()
                actionButton(systemImage: "square.and.arrow.up", action: shareText)
                Spacer()
                deleteButton
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(.red)
                        .frame(width: 44, height: 44)
                        .background(
                            Circle()
                                .fill(Color(.systemGray5))
                        )
                }
            }
            .padding(.horizontal, 32)
            .padding(.top, 16)
            .padding(.bottom, 16)

            // Metadata tags: language, size, date.
            HStack(spacing: 6) {
                tag(record.language, color: .blue)
                tag(record.textSize.rawValue.capitalized, color: .orange)
                tag(record.savedAt.formatted(date: .abbreviated, time: .shortened), color: .green)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 12)

            SelectableTextView(text: record.text, selectedText: $selectedText)
        }
        .background(Color(.systemBackground))
        .presentationDragIndicator(.hidden)
        .interactiveDismissDisabled()
        .presentationBackgroundInteraction(.disabled)
        .overlay {
            if let message = confirmationMessage {
                confirmationOverlay(message: message)
            }
        }
    }

    // MARK: - Actions

    private func copyText() {
        UIPasteboard.general.string = activeText
        showConfirmation("Copied")
    }

    // Walks the VC chain to find the topmost presenter for the share sheet.
    private func shareText() {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.keyWindow?.rootViewController else { return }

        var topVC = root
        while let next = topVC.presentedViewController {
            topVC = next
        }
        let activityVC = UIActivityViewController(
            activityItems: [activeText],
            applicationActivities: nil
        )
        topVC.present(activityVC, animated: true)
    }

    private func deleteRecord() {
        modelContext.delete(record)
        dismiss()
    }

    // MARK: - Helpers

    private func showConfirmation(_ message: String) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
            confirmationMessage = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            withAnimation(.easeOut(duration: 0.3)) {
                confirmationMessage = nil
            }
        }
    }

    private var deleteButton: some View {
        Button(action: deleteRecord) {
            Image(systemName: "trash")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(.red)
                .frame(width: 44, height: 44)
                .background(
                    Circle()
                        .fill(Color(.systemGray5))
                )
        }
    }

    private func actionButton(systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(.primary)
                .frame(width: 44, height: 44)
                .background(
                    Circle()
                        .fill(Color(.systemGray5))
                )
        }
    }

    private func tag(_ title: String, color: Color) -> some View {
        Text(title)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundStyle(color)
    }

    private func confirmationOverlay(message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(.green)
            Text(message)
                .font(.headline)
                .foregroundStyle(.primary)
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .transition(.scale.combined(with: .opacity))
    }
}
