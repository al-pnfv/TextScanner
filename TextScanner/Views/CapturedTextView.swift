//
//  CapturedTextView.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI
import SwiftData
import NaturalLanguage
import UIKit

/// Full-screen sheet displaying captured text with copy, share, and save actions.
///
/// The text supports native iOS text selection via long-press.
/// Actions operate on the selected text if any, otherwise on the full text.
struct CapturedTextView: View {
    let capturedText: String
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var confirmationMessage: String?
    @State private var selectedText: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                actionButton(systemImage: "doc.on.doc", action: copyText)
                Spacer()
                actionButton(systemImage: "square.and.arrow.up", action: shareText)
                Spacer()
                actionButton(systemImage: "square.and.arrow.down", action: saveText)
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

            SelectableTextView(text: capturedText, selectedText: $selectedText)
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

    /// The text to act on: user selection if any, otherwise the full captured text.
    private var activeText: String {
        if let selected = selectedText, !selected.isEmpty {
            return selected
        }
        return capturedText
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

    // MARK: - Actions

    private func copyText() {
        UIPasteboard.general.string = activeText
        showConfirmation("Copied")
    }

    private func shareText() {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.keyWindow?.rootViewController else { return }

        let presented = root.presentedViewController ?? root
        let activityVC = UIActivityViewController(
            activityItems: [activeText],
            applicationActivities: nil
        )
        presented.present(activityVC, animated: true)
    }

    private func saveText() {
        let textToSave = activeText
        let fetchText = textToSave
        let descriptor = FetchDescriptor<ScanRecord>(
            predicate: #Predicate { $0.text == fetchText }
        )
        let exists = (try? modelContext.fetchCount(descriptor)) ?? 0 > 0

        if exists {
            showConfirmation("Already Saved")
            return
        }

        let language = detectLanguage(textToSave)
        let size = TextSize.from(characterCount: textToSave.count)
        let record = ScanRecord(
            text: textToSave,
            language: language,
            textSize: size
        )
        modelContext.insert(record)
        showConfirmation("Saved")
    }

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

    // MARK: - Language Detection

    private func detectLanguage(_ text: String) -> String {
        let lines = text.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        var detected: [NLLanguage] = []
        let recognizer = NLLanguageRecognizer()

        for line in lines {
            recognizer.reset()
            recognizer.processString(line)
            if let lang = recognizer.dominantLanguage, !detected.contains(lang) {
                detected.append(lang)
            }
        }

        if detected.isEmpty {
            recognizer.reset()
            recognizer.processString(text)
            if let lang = recognizer.dominantLanguage {
                detected.append(lang)
            }
        }

        guard !detected.isEmpty else { return "Unknown" }
        if detected.count > 1 { return "Multi" }
        return Locale.current.localizedString(forLanguageCode: detected[0].rawValue)
            ?? detected[0].rawValue
    }

    // MARK: - Save Confirmation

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

// MARK: - SelectableTextView

/// UITextView wrapper that provides native text selection on read-only text.
struct SelectableTextView: UIViewRepresentable {
    let text: String
    @Binding var selectedText: String?

    func makeCoordinator() -> Coordinator {
        Coordinator(selectedText: $selectedText)
    }

    func makeUIView(context: Context) -> NoMenuTextView {
        let textView = NoMenuTextView()
        textView.isEditable = false
        textView.isSelectable = true
        textView.font = .preferredFont(forTextStyle: .body)
        textView.textColor = .label
        textView.backgroundColor = .clear
        textView.textContainerInset = UIEdgeInsets(top: 16, left: 12, bottom: 16, right: 12)
        textView.delegate = context.coordinator
        return textView
    }

    func updateUIView(_ uiView: NoMenuTextView, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }
    }

    class Coordinator: NSObject, UITextViewDelegate {
        @Binding var selectedText: String?

        init(selectedText: Binding<String?>) {
            _selectedText = selectedText
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            guard let range = textView.selectedTextRange else {
                selectedText = nil
                return
            }
            let selected = textView.text(in: range)
            selectedText = (selected?.isEmpty == false) ? selected : nil
        }
    }
}

/// UITextView subclass that suppresses the Cut/Copy/Paste context menu
/// while preserving selection handles and highlights.
class NoMenuTextView: UITextView {
    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        false
    }
}
