import Foundation
import SwiftData
import WidgetKit
import OSLog

/// お気に入りペアの登録・解除・ウィジェット同期を一手に引き受ける。
/// ConvertScreen の★トグルと FavoritesListView の両方がここを通ることで、
/// どの経路の変更でもウィジェット同期が漏れない。
@MainActor
struct FavoritesStore {
    /// 初回起動時に入れる既定のペア。
    static let defaultPairs: [(from: String, to: String)] = [
        ("USD", "JPY"),
        ("EUR", "USD"),
        ("GBP", "USD"),
        ("USD", "CNY"),
    ]

    let modelContext: ModelContext

    func isFavorite(from: String, to: String) -> Bool {
        !matches(from: from, to: to).isEmpty
    }

    /// 既定のお気に入りを一度だけ入れる。
    ///
    /// 「お気に入りが空か」で判定してはいけない。全部消したユーザーは新規
    /// インストールと見分けがつかず、起動のたびに既定が蘇る。判定は呼び出し側が
    /// 持つ永続フラグ（`alreadySeeded`）で行い、空かどうかはフラグ導入前から
    /// 使っているユーザーに既定を積み増さないための追加条件として見る。
    ///
    /// - Parameter alreadySeeded: 過去にシード済みとして記録されているか
    /// - Returns: 既定を挿入したら true（呼び出し側はこの後フラグを立てる）
    @discardableResult
    func seedDefaultsIfNeeded(alreadySeeded: Bool) -> Bool {
        guard !alreadySeeded, allFavorites().isEmpty else { return false }

        for (index, pair) in Self.defaultPairs.enumerated() {
            modelContext.insert(
                FavoriteConversion(
                    categoryKey: "currency",
                    fromUnitSymbol: pair.from,
                    toUnitSymbol: pair.to,
                    displayOrder: index
                )
            )
        }
        syncToWidget()
        return true
    }

    func add(from: String, to: String) {
        let maxOrder = allFavorites().map(\.displayOrder).max() ?? -1
        let favorite = FavoriteConversion(
            categoryKey: "currency",
            fromUnitSymbol: from,
            toUnitSymbol: to,
            displayOrder: maxOrder + 1
        )
        modelContext.insert(favorite)
        syncToWidget()
    }

    /// 「+」シート経由で同一ペアが重複登録されていても、まとめて全部消す。
    func removeAll(from: String, to: String) {
        for favorite in matches(from: from, to: to) {
            modelContext.delete(favorite)
        }
        syncToWidget()
    }

    /// - Returns: トグル後に登録済みなら true
    @discardableResult
    func toggle(from: String, to: String) -> Bool {
        if isFavorite(from: from, to: to) {
            removeAll(from: from, to: to)
            return false
        }
        add(from: from, to: to)
        return true
    }

    func clearAll() {
        for favorite in allFavorites() {
            modelContext.delete(favorite)
        }
        syncToWidget()
    }

    /// Fetches the current rate of every favorite into `cachedRate`, which the
    /// Favorites widget, the favorites list and the multi-currency row read.
    ///
    /// Nothing else writes `cachedRate`, so without this the widget showed
    /// "--" forever. One `convert` per favorite; the service caches rates per
    /// base for an hour, so the default four favorites cost three requests at
    /// most. A favorite whose rate can't be fetched keeps its previous rate.
    /// No favorites, no requests.
    func refreshRates(using service: CurrencyServiceProtocol) async {
        let favorites = allFavorites()
        guard !favorites.isEmpty else { return }
        for favorite in favorites {
            do {
                let result = try await service.convert(
                    amount: 1, from: favorite.fromUnitSymbol, to: favorite.toUnitSymbol
                )
                if result.rate.isFinite, result.rate > 0 {
                    favorite.cachedRate = result.rate
                }
            } catch {
                Logger.data.info("Favorite rate unavailable for \(favorite.fromUnitSymbol)→\(favorite.toUnitSymbol): \(error.localizedDescription)")
            }
        }
        do {
            try modelContext.save()
        } catch {
            Logger.data.error("Failed to save favorite rates: \(error.localizedDescription)")
        }
        syncToWidget()
    }

    func syncToWidget() {
        let shared = allFavorites().map { fav in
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

    // MARK: - Private

    private func matches(from: String, to: String) -> [FavoriteConversion] {
        let predicate = #Predicate<FavoriteConversion> {
            $0.categoryKey == "currency" &&
            $0.fromUnitSymbol == from &&
            $0.toUnitSymbol == to
        }
        return fetch(FetchDescriptor(predicate: predicate))
    }

    private func allFavorites() -> [FavoriteConversion] {
        fetch(FetchDescriptor<FavoriteConversion>(sortBy: [SortDescriptor(\.displayOrder)]))
    }

    private func fetch(_ descriptor: FetchDescriptor<FavoriteConversion>) -> [FavoriteConversion] {
        do {
            return try modelContext.fetch(descriptor)
        } catch {
            Logger.data.error("FavoritesStore fetch failed: \(error.localizedDescription)")
            return []
        }
    }
}
