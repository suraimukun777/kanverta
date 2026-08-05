import Foundation
import SwiftData
import WidgetKit
import OSLog

/// お気に入りペアの登録・解除・ウィジェット同期を一手に引き受ける。
/// ConvertScreen の★トグルと FavoritesListView の両方がここを通ることで、
/// どの経路の変更でもウィジェット同期が漏れない。
@MainActor
struct FavoritesStore {
    let modelContext: ModelContext

    func isFavorite(from: String, to: String) -> Bool {
        !matches(from: from, to: to).isEmpty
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
