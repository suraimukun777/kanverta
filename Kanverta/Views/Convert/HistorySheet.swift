import SwiftUI
import SwiftData

struct HistorySheet: View {
    enum Tab: Hashable { case history, favorites }

    var onSelect: ((_ from: String, _ to: String, _ amount: Double) -> Void)?
    var onSelectFavorite: ((_ from: String, _ to: String) -> Void)?

    @State private var selectedTab: Tab

    init(
        initialTab: Tab = .history,
        onSelect: ((_ from: String, _ to: String, _ amount: Double) -> Void)? = nil,
        onSelectFavorite: ((_ from: String, _ to: String) -> Void)? = nil
    ) {
        _selectedTab = State(initialValue: initialTab)
        self.onSelect = onSelect
        self.onSelectFavorite = onSelectFavorite
    }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \ConversionHistory.timestamp, order: .reverse)
    private var allHistory: [ConversionHistory]

    @State private var searchText = ""
    @State private var showClearConfirmation = false
    @State private var showExportOptions = false
    @State private var exportFileURL: URL?
    @State private var expandedEntryID: UUID?

    private var filteredHistory: [ConversionHistory] {
        if searchText.isEmpty {
            return allHistory
        }
        let query = searchText.uppercased()
        return allHistory.filter {
            $0.fromUnitSymbol.uppercased().contains(query) ||
            $0.toUnitSymbol.uppercased().contains(query)
        }
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $selectedTab) {
                    Text(String(localized: "nav.history")).tag(Tab.history)
                    Text(String(localized: "nav.favorites")).tag(Tab.favorites)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 8)

                // 中身は常に残りの高さを占めること。List は自分で広がるが
                // 空状態（EmptyStateView）は必要な高さしか取らないため、
                // これが無いと VStack ごと縮んで画面中央に寄り、セグメントが
                // 上端から半分ほど落ちて見える。
                Group {
                    switch selectedTab {
                    case .history:
                        historyContent
                    case .favorites:
                        FavoritesListView(onSelect: onSelectFavorite)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle(selectedTab == .history
                ? String(localized: "nav.history")
                : String(localized: "nav.favorites"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if selectedTab == .history {
                    ToolbarItem(placement: .topBarLeading) {
                        if !allHistory.isEmpty {
                            HStack(spacing: 12) {
                                Button(role: .destructive) {
                                    showClearConfirmation = true
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(Color.kanvertaError)
                                }

                                Button {
                                    showExportOptions = true
                                } label: {
                                    Image(systemName: "square.and.arrow.up")
                                }
                            }
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "button.done")) { dismiss() }
                }
            }
            .confirmationDialog(
                String(localized: "history.clearAll"),
                isPresented: $showClearConfirmation,
                titleVisibility: .visible
            ) {
                Button(String(localized: "history.deleteAll"), role: .destructive) {
                    clearAll()
                }
                Button(String(localized: "button.cancel"), role: .cancel) {}
            } message: {
                Text(String(localized: "history.deleteConfirm"))
            }
            .confirmationDialog(
                String(localized: "export.title"),
                isPresented: $showExportOptions,
                titleVisibility: .visible
            ) {
                Button(String(localized: "export.csv")) {
                    exportHistory(format: .csv)
                }
                Button(String(localized: "export.json")) {
                    exportHistory(format: .json)
                }
                Button(String(localized: "button.cancel"), role: .cancel) {}
            } message: {
                Text(String(localized: "export.message"))
            }
            .sheet(isPresented: Binding(
                get: { exportFileURL != nil },
                set: { if !$0 { exportFileURL = nil } }
            )) {
                if let url = exportFileURL {
                    ShareSheet(items: [url])
                }
            }
        }
    }

    // MARK: - History Content

    private var historyContent: some View {
        Group {
            if allHistory.isEmpty {
                EmptyStateView(
                    icon: "clock.arrow.circlepath",
                    title: String(localized: "history.empty.title"),
                    description: String(localized: "history.empty.description")
                )
            } else {
                historyList
            }
        }
        .searchable(text: $searchText, prompt: String(localized: "history.filterPrompt"))
    }

    // MARK: - List

    private var historyList: some View {
        List {
            if filteredHistory.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                ForEach(groupedByDay, id: \.key) { day, entries in
                    Section(day) {
                        ForEach(entries) { entry in
                            historyRow(entry)
                        }
                        .onDelete { offsets in
                            deleteEntries(from: entries, at: offsets)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    // MARK: - Grouped Data

    private var groupedByDay: [(key: String, value: [ConversionHistory])] {
        let grouped = Dictionary(grouping: filteredHistory) { entry -> String in
            if entry.timestamp.isWithin(days: 1) {
                return String(localized: "history.today")
            } else if entry.timestamp.isWithin(days: 2) {
                return String(localized: "history.yesterday")
            } else {
                return Date.dayLabel(for: entry.timestamp)
            }
        }
        return grouped.sorted { lhs, rhs in
            let lhsDate = lhs.value.first?.timestamp ?? .distantPast
            let rhsDate = rhs.value.first?.timestamp ?? .distantPast
            return lhsDate > rhsDate
        }
    }

    // MARK: - Row

    private func historyRow(_ entry: ConversionHistory) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy) {
                    if expandedEntryID == entry.id {
                        expandedEntryID = nil
                    } else {
                        expandedEntryID = entry.id
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    // Currency flags
                    let fromInfo = CurrencyService.currencyInfo(for: entry.fromUnitSymbol)
                    let toInfo = CurrencyService.currencyInfo(for: entry.toUnitSymbol)

                    Text(fromInfo.flagEmoji)
                        .font(.title2)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text(NumberFormattingHelper.formatAmount(entry.fromValue, currencyCode: entry.fromUnitSymbol))
                                .font(.subheadline.weight(.semibold))
                            Text(entry.fromUnitSymbol)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)

                            Image(systemName: "arrow.right")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)

                            Text(NumberFormattingHelper.formatAmount(entry.toValue, currencyCode: entry.toUnitSymbol))
                                .font(.subheadline.weight(.semibold))
                            Text(entry.toUnitSymbol)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                        }

                        HStack(spacing: 4) {
                            if let rate = entry.exchangeRate {
                                Text(String(localized: "history.rate \(String(format: "%.4f", rate))"))
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }

                            Text("·")
                                .foregroundStyle(.tertiary)

                            Text(entry.timestamp.relativeFormatted)
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }

                    Spacer()

                    Text(toInfo.flagEmoji)
                        .font(.title2)

                    Image(systemName: expandedEntryID == entry.id ? "chevron.up" : "chevron.down")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .padding(.vertical, 2)
            }
            .tint(.primary)

            if expandedEntryID == entry.id {
                VStack(alignment: .leading, spacing: 8) {
                    Divider()

                    if let rate = entry.exchangeRate {
                        HStack {
                            Text(String(localized: "history.detail.rate"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(String(format: "%.6f", rate))
                                .font(.caption.monospacedDigit())
                        }
                    }

                    HStack {
                        Text(String(localized: "history.detail.dateTime"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(entry.timestamp.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                    }

                    HStack {
                        Text(String(localized: "history.detail.source"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(entry.source.rawValue.capitalized)
                            .font(.caption)
                    }

                    if let formula = entry.formulaExpression, !formula.isEmpty {
                        HStack {
                            Text(String(localized: "history.detail.formula"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(formula)
                                .font(.caption.monospaced())
                        }
                    }

                    Button {
                        onSelect?(entry.fromUnitSymbol, entry.toUnitSymbol, entry.fromValue)
                        dismiss()
                    } label: {
                        Text(String(localized: "history.detail.reuse"))
                            .font(.caption.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Color.kanvertaAccent.opacity(0.12))
                            .foregroundStyle(Color.kanvertaAccent)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 8)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    // MARK: - Helpers

    private func deleteEntries(from source: [ConversionHistory], at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(source[index])
        }
    }

    private func clearAll() {
        for entry in allHistory {
            modelContext.delete(entry)
        }
    }

    private func exportHistory(format: ExportFormat) {
        let data = filteredHistory.isEmpty ? allHistory : filteredHistory
        guard let url = ExportService.generateExportFile(from: Array(data), format: format) else {
            return
        }
        exportFileURL = url
    }
}

#Preview {
    HistorySheet()
        .modelContainer(for: [ConversionHistory.self])
}
