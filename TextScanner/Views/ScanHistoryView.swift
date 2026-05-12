//
//  ScanHistoryView.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 13/05/2026.
//

import SwiftUI
import SwiftData

// Scan history with search, language/size filters, and swipe-to-delete.
struct ScanHistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ScanRecord.savedAt, order: .reverse) private var allRecords: [ScanRecord]

    @State private var searchText = ""
    @State private var selectedLanguage: String?
    @State private var selectedSize: TextSize?
    @State private var showFilters = false
    @State private var selectedRecord: ScanRecord?

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    // Filters records by search text, language, and size.
    private var filteredRecords: [ScanRecord] {
        allRecords.filter { record in
            let matchesSearch: Bool
            if searchText.isEmpty {
                matchesSearch = true
            } else {
                let dateString = Self.dateFormatter.string(from: record.savedAt)
                matchesSearch = record.text.localizedCaseInsensitiveContains(searchText) ||
                    dateString.localizedCaseInsensitiveContains(searchText)
            }
            let matchesLanguage = selectedLanguage == nil || record.language == selectedLanguage
            let matchesSize = selectedSize == nil || record.textSize == selectedSize
            return matchesSearch && matchesLanguage && matchesSize
        }
    }

    private var availableLanguages: [String] {
        Array(Set(allRecords.map(\.language))).sorted()
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            filterBar
            searchBar

            if filteredRecords.isEmpty {
                emptyState
            } else {
                recordList
            }
        }
        .background(Color(.systemBackground))
        .presentationDragIndicator(.hidden)
        .interactiveDismissDisabled()
        .presentationBackgroundInteraction(.disabled)
        .sheet(item: $selectedRecord) { record in
            ScanDetailView(record: record)
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        VStack(spacing: 0) {
            HStack {
                actionButton(systemImage: "line.3.horizontal.decrease.circle") {
                    withAnimation { showFilters.toggle() }
                }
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
        }
    }

    // MARK: - Filters

    @ViewBuilder
    private var filterBar: some View {
        if showFilters {
            VStack(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Text("Language:")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        filterTag(title: "All", isSelected: selectedLanguage == nil) {
                            selectedLanguage = nil
                        }
                        ForEach(availableLanguages, id: \.self) { language in
                            filterTag(title: language, isSelected: selectedLanguage == language) {
                                selectedLanguage = language
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Text("Size:")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        filterTag(title: "All", isSelected: selectedSize == nil) {
                            selectedSize = nil
                        }
                        ForEach(TextSize.allCases, id: \.self) { size in
                            filterTag(title: size.rawValue.capitalized, isSelected: selectedSize == size) {
                                selectedSize = size
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }
            }
            .padding(.vertical, 8)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    // MARK: - Search

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search by text or date", text: $searchText)
                .textFieldStyle(.plain)
        }
        .padding(10)
        .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }

    // MARK: - List

    private var recordList: some View {
        List {
            ForEach(filteredRecords) { record in
                Button {
                    selectedRecord = record
                } label: {
                    recordRow(record)
                }
                .listRowInsets(EdgeInsets(top: 10, leading: 24, bottom: 10, trailing: 24))
            }
            .onDelete(perform: deleteRecords)
        }
        .listStyle(.plain)
    }

    private func recordRow(_ record: ScanRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(record.text)
                .font(.body)
                .foregroundStyle(.primary)
                .lineLimit(2)

            HStack(spacing: 6) {
                tag(record.language, color: .blue)
                tag(record.textSize.rawValue.capitalized, color: .orange)
                tag(Self.dateFormatter.string(from: record.savedAt), color: .green)
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text(allRecords.isEmpty ? "No saved scans yet" : "No matches")
                .font(.headline)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Helpers

    private func tag(_ title: String, color: Color) -> some View {
        Text(title)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundStyle(color)
    }

    private func filterTag(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isSelected ? Color.blue.opacity(0.2) : Color(.systemGray5),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? Color.blue : .primary)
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

    private func deleteRecords(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(filteredRecords[index])
        }
    }
}
