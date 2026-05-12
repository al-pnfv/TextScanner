//
//  CapturedTextView.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI
import SwiftData
import NaturalLanguage

// Sheet displaying captured text with copy, share, and save actions.
// Supports native text selection; actions operate on selection or full text.
struct CapturedTextView: View {
    let capturedText: String
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var confirmationMessage: String?
    @State private var selectedText: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                ActionButton(systemImage: "doc.on.doc", action: copyText)
                Spacer()
                ActionButton(systemImage: "square.and.arrow.up", action: shareText)
                Spacer()
                ActionButton(systemImage: "square.and.arrow.down", action: saveText)
                Spacer()
                ActionButton(systemImage: "xmark", color: .red) { dismiss() }
            }
            .padding(.horizontal, 32)
            .padding(.top, 16)
            .padding(.bottom, 16)

            SelectableTextView(text: capturedText, selectedText: $selectedText)
        }
        .lockedSheet()
        .confirmationOverlay(message: $confirmationMessage)
    }

    // Uses selected text if any, otherwise the full captured text.
    private var activeText: String {
        if let selected = selectedText, !selected.isEmpty {
            return selected
        }
        return capturedText
    }

    // MARK: - Actions

    private func copyText() {
        UIPasteboard.general.string = activeText
        showConfirmation("Copied", binding: $confirmationMessage)
    }

    private func shareText() {
        ShareHelper.share(activeText)
    }

    // Saves text to SwiftData; skips if duplicate exists.
    private func saveText() {
        let textToSave = activeText
        let fetchText = textToSave
        let descriptor = FetchDescriptor<ScanRecord>(
            predicate: #Predicate { $0.text == fetchText }
        )
        let exists = (try? modelContext.fetchCount(descriptor)) ?? 0 > 0

        if exists {
            showConfirmation("Already Saved", binding: $confirmationMessage)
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
        showConfirmation("Saved", binding: $confirmationMessage)
    }

    // MARK: - Language Detection

    // Detects language per line; returns "Multi" for mixed-language text.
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
}

// MARK: - SelectableTextView

// UITextView wrapper providing native text selection on read-only text.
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
            let newValue: String?
            if let range = textView.selectedTextRange,
               let selected = textView.text(in: range),
               !selected.isEmpty {
                newValue = selected
            } else {
                newValue = nil
            }
            DispatchQueue.main.async {
                self.selectedText = newValue
            }
        }
    }
}

// UITextView that suppresses Cut/Copy/Paste menu while keeping selection.
class NoMenuTextView: UITextView {
    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        false
    }
}
