//
//  LanguageSelectionView.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 13/05/2026.
//

import SwiftUI

// Language picker with checkboxes and an Auto button to clear selection.
struct LanguageSelectionView: View {
    @Binding var selectedLanguages: Set<RecognitionLanguage>
    @Environment(\.dismiss) private var dismiss

    private var isAuto: Bool { selectedLanguages.isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                autoButton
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

            List {
                ForEach(RecognitionLanguage.allCases) { language in
                    Button {
                        toggleLanguage(language)
                    } label: {
                        HStack {
                            Image(systemName: selectedLanguages.contains(language)
                                  ? "checkmark.square.fill"
                                  : "square")
                                .font(.system(size: 22))
                                .foregroundStyle(selectedLanguages.contains(language) ? .blue : .secondary)
                            Text(language.displayName)
                                .font(.body)
                                .foregroundStyle(.primary)
                            Spacer()
                        }
                    }
                }
            }
            .listStyle(.plain)
        }
        .background(Color(.systemBackground))
        .presentationDragIndicator(.hidden)
        .interactiveDismissDisabled()
        .presentationBackgroundInteraction(.disabled)
    }

    // Amber pill button that resets to auto-detect mode.
    private var autoButton: some View {
        Button {
            selectedLanguages.removeAll()
        } label: {
            Text("Auto")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(isAuto ? .black : .primary)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(
                    Capsule()
                        .fill(isAuto ? Color(red: 1.0, green: 0.82, blue: 0.28) : Color(.systemGray5))
                )
        }
    }

    private func toggleLanguage(_ language: RecognitionLanguage) {
        if selectedLanguages.contains(language) {
            selectedLanguages.remove(language)
        } else {
            selectedLanguages.insert(language)
        }
    }
}
