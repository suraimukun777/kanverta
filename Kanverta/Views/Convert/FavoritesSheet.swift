import SwiftUI
import SwiftData
import WidgetKit

struct FavoritesSheet: View {
    var onSelect: ((_ from: String, _ to: String) -> Void)?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \FavoriteConversion.displayOrder, order: .forward)
    private var favorites: [FavoriteConversion]

    @State private var showAddSheet = false
    @State private var showClearConfirmation = false

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Group {
                if favorites.isEmpty {
                    EmptyStateView(
                        icon: "star.slash",
                        title: String(localized: "favorites.empty.title"),
                        description: String(localized: "favorites.empty.description"),
                        actionTitle: String(localized: "favorites.addFavorite"),
                        action: { showAddSheet = true }
                    )
                } else {
                    favoritesList
                }
            }
            .navigationTitle(String(localized: "nav.favorites"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    if !favorites.isEmpty {
                        EditButton()
                    }
                    Button {
                        showAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                            .foregroundStyle(Color.kanvertaAccent)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "button.done")) { dismiss() }
                }
            }
            .confirmationDialog(
                String(localized: "favorites.clearAll"),
                isPresented: $showClearConfirmation,
                titleVisibility: .visible
            ) {
                Button(String(localized: "history.deleteAll"), role: .destructive) {
                    clearAll()
                }
                Button(String(localized: "button.cancel"), role: .cancel) {}
            } message: {
                Text(String(localized: "favorites.clearConfirm"))
            }
            .sheet(isPresented: $showAddSheet) {
                AddFavoritePairSheet { from, to in
                    addFavorite(from: from, to: to)
                }
            }
        }
    }

    // MARK: - List

    private var favoritesList: some View {
        List {
            ForEach(favorites) { favorite in
                favoriteRow(favorite)
            }
            .onMove(perform: moveFavorites)
            .onDelete(perform: deleteFavorites)

            Section {
                Button(role: .destructive) {
                    showClearConfirmation = true
                } label: {
                    HStack {
                        Spacer()
                        Text(String(localized: "favorites.clearAll"))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.kanvertaError)
                        Spacer()
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    // MARK: - Row

    private func favoriteRow(_ favorite: FavoriteConversion) -> some View {
        Button {
            favorite.recordUsage()
            onSelect?(favorite.fromUnitSymbol, favorite.toUnitSymbol)
            dismiss()
        } label: {
            HStack(spacing: 10) {
                let fromInfo = CurrencyService.currencyInfo(for: favorite.fromUnitSymbol)
                let toInfo = CurrencyService.currencyInfo(for: favorite.toUnitSymbol)

                Text(fromInfo.flagEmoji)
                    .font(.title2)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(favorite.fromUnitSymbol)
                            .font(.subheadline.weight(.semibold))

                        Image(systemName: "arrow.right")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)

                        Text(favorite.toUnitSymbol)
                            .font(.subheadline.weight(.semibold))
                    }

                    HStack(spacing: 4) {
                        if !fromInfo.name.isEmpty {
                            Text(fromInfo.name)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                        if let rate = favorite.cachedRate {
                            Text("·")
                                .foregroundStyle(.tertiary)

                            Text(String(localized: "history.rate \(String(format: "%.4f", rate))"))
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }

                Spacer()

                Text(toInfo.flagEmoji)
                    .font(.title2)
            }
            .padding(.vertical, 2)
        }
        .tint(.primary)
    }

    // MARK: - Helpers

    private func moveFavorites(from source: IndexSet, to destination: Int) {
        var ordered = favorites.sorted { $0.displayOrder < $1.displayOrder }
        ordered.move(fromOffsets: source, toOffset: destination)
        for (index, item) in ordered.enumerated() {
            item.displayOrder = index
        }
        syncFavoritesToWidget()
    }

    private func deleteFavorites(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(favorites[index])
        }
        syncFavoritesToWidget()
    }

    private func addFavorite(from: String, to: String) {
        let maxOrder = favorites.map(\.displayOrder).max() ?? -1
        let favorite = FavoriteConversion(
            categoryKey: "currency",
            fromUnitSymbol: from,
            toUnitSymbol: to,
            displayOrder: maxOrder + 1
        )
        modelContext.insert(favorite)
        syncFavoritesToWidget()
    }

    private func clearAll() {
        for entry in favorites {
            modelContext.delete(entry)
        }
        syncFavoritesToWidget()
    }

    private func syncFavoritesToWidget() {
        let descriptor = FetchDescriptor<FavoriteConversion>()
        let current: [FavoriteConversion]
        do {
            current = try modelContext.fetch(descriptor)
        } catch {
            return
        }
        let shared = current.map { fav in
            SharedFavorite(
                id: fav.id,
                fromCurrency: fav.fromUnitSymbol,
                toCurrency: fav.toUnitSymbol,
                rate: fav.cachedRate
            )
        }
        WidgetDataService.saveFavorites(shared)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

// MARK: - Add Favorite Pair Sheet

private struct AddFavoritePairSheet: View {
    let onAdd: (_ from: String, _ to: String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var fromCode = "USD"
    @State private var toCode = "JPY"
    @State private var showFromPicker = false
    @State private var showToPicker = false

    var body: some View {
        NavigationStack {
            List {
                Section(String(localized: "favorites.from")) {
                    Button {
                        showFromPicker = true
                    } label: {
                        currencyLabel(for: fromCode)
                    }
                    .buttonStyle(.plain)
                }

                Section(String(localized: "favorites.to")) {
                    Button {
                        showToPicker = true
                    } label: {
                        currencyLabel(for: toCode)
                    }
                    .buttonStyle(.plain)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(String(localized: "nav.addFavorite"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "button.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "button.add")) {
                        onAdd(fromCode, toCode)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.kanvertaAccent)
                    .disabled(fromCode == toCode)
                }
            }
            .sheet(isPresented: $showFromPicker) {
                CurrencyPickerSheet(selectedCode: fromCode) { code in
                    fromCode = code
                }
            }
            .sheet(isPresented: $showToPicker) {
                CurrencyPickerSheet(selectedCode: toCode) { code in
                    toCode = code
                }
            }
        }
    }

    private func currencyLabel(for code: String) -> some View {
        let info = CurrencyService.currencyInfo(for: code)
        return HStack(spacing: 12) {
            Text(info.flagEmoji)
                .font(.title3)

            VStack(alignment: .leading, spacing: 2) {
                Text(code)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(info.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
    }
}

#Preview {
    FavoritesSheet()
        .modelContainer(for: [FavoriteConversion.self])
}
