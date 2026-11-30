import Foundation
import WidgetKit

/// Lightweight data bridge between the main app and Widget extension via AppGroup UserDefaults.
enum WidgetDataService {

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: SharedConstants.appGroupID)
    }

    private typealias Key = SharedConstants.WidgetKey

    // MARK: - Widget Reload

    /// Forces all WidgetKit timelines to reload immediately.
    /// Call from the main app (e.g. AppDelegate) after updating shared data.
    static func reloadAllWidgets() {
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - Write (Main App)

    static func saveConversion(from: String, to: String, rate: Double, previousRate: Double?) {
        guard let defaults else { return }
        defaults.set(from, forKey: Key.fromCurrency)
        defaults.set(to, forKey: Key.toCurrency)
        defaults.set(rate, forKey: Key.currentRate)
        if let prev = previousRate {
            defaults.set(prev, forKey: Key.previousRate)
        }
        defaults.set(Date().timeIntervalSince1970, forKey: Key.lastUpdated)

        // Append to rate history (keep last 10)
        var history = defaults.array(forKey: Key.rateHistory) as? [Double] ?? []
        history.append(rate)
        if history.count > 10 { history = Array(history.suffix(10)) }
        defaults.set(history, forKey: Key.rateHistory)
    }

    /// Swaps the widget's pair and inverts its rates, so 1 USD = 160 JPY
    /// becomes 1 JPY = 0.00625 USD. (The widget's swap button used to swap
    /// only the names, leaving the old rate under the new pair.)
    static func swapPair() {
        guard let defaults else { return }
        let from = defaults.string(forKey: Key.fromCurrency) ?? "USD"
        let to = defaults.string(forKey: Key.toCurrency) ?? "JPY"
        defaults.set(to, forKey: Key.fromCurrency)
        defaults.set(from, forKey: Key.toCurrency)
        func inverted(_ rate: Double) -> Double { rate > 0 ? 1 / rate : 0 }
        defaults.set(inverted(defaults.double(forKey: Key.currentRate)), forKey: Key.currentRate)
        defaults.set(inverted(defaults.double(forKey: Key.previousRate)), forKey: Key.previousRate)
        let history = defaults.array(forKey: Key.rateHistory) as? [Double] ?? []
        defaults.set(history.map(inverted), forKey: Key.rateHistory)
    }

    static func saveFavorites(_ favorites: [SharedFavorite]) {
        guard let defaults else { return }
        if let data = try? JSONEncoder().encode(favorites) {
            defaults.set(data, forKey: Key.favorites)
        }
    }

    // MARK: - Read (Widget)

    static func loadQuickConvert() -> QuickConvertData {
        guard let defaults else { return .placeholder }
        let timestamp = defaults.double(forKey: Key.lastUpdated)
        let lastUpdated = timestamp > 0 ? Date(timeIntervalSince1970: timestamp) : Date()
        return QuickConvertData(
            fromCurrency: defaults.string(forKey: Key.fromCurrency) ?? "USD",
            toCurrency: defaults.string(forKey: Key.toCurrency) ?? "JPY",
            rate: defaults.double(forKey: Key.currentRate),
            lastUpdated: lastUpdated
        )
    }

    static func loadRateTracker() -> RateTrackerData {
        guard let defaults else { return .placeholder }
        return RateTrackerData(
            fromCurrency: defaults.string(forKey: Key.fromCurrency) ?? "USD",
            toCurrency: defaults.string(forKey: Key.toCurrency) ?? "JPY",
            currentRate: defaults.double(forKey: Key.currentRate),
            previousRate: defaults.double(forKey: Key.previousRate),
            rateHistory: defaults.array(forKey: Key.rateHistory) as? [Double] ?? []
        )
    }

    static func loadFavorites() -> [SharedFavorite] {
        guard let defaults,
              let data = defaults.data(forKey: Key.favorites) else { return [] }
        return (try? JSONDecoder().decode([SharedFavorite].self, from: data)) ?? []
    }

    static func loadLockScreen() -> LockScreenData {
        guard let defaults else { return .placeholder }
        let from = defaults.string(forKey: Key.fromCurrency) ?? "USD"
        let to = defaults.string(forKey: Key.toCurrency) ?? "JPY"
        let rate = defaults.double(forKey: Key.currentRate)
        return LockScreenData(
            pair: "\(from)/\(to)",
            rate: rate > 0 ? String(format: "%.2f", rate) : "--"
        )
    }
}

// MARK: - Shared Data Types

struct QuickConvertData {
    let fromCurrency: String
    let toCurrency: String
    let rate: Double
    let lastUpdated: Date

    static let placeholder = QuickConvertData(
        fromCurrency: "USD", toCurrency: "JPY", rate: 0, lastUpdated: Date()
    )
}

struct RateTrackerData {
    let fromCurrency: String
    let toCurrency: String
    let currentRate: Double
    let previousRate: Double
    let rateHistory: [Double]

    static let placeholder = RateTrackerData(
        fromCurrency: "USD", toCurrency: "JPY", currentRate: 0, previousRate: 0, rateHistory: []
    )
}

struct SharedFavorite: Codable, Identifiable {
    let id: UUID
    let fromCurrency: String
    let toCurrency: String
    let rate: Double?
}

struct LockScreenData {
    let pair: String
    let rate: String

    static let placeholder = LockScreenData(pair: "USD/JPY", rate: "--")
}

/// Rows of the Favorites widget, built here (Shared) so the app's tests can
/// check them — the widget extension itself can't be imported by tests.
enum WidgetFavoritesContent {
    struct Row: Equatable {
        let from: String
        let to: String
        let value: String
    }

    /// One row per favorite. No favorites gives no rows: the widget then shows
    /// a hint instead of sample data that looked like real rates.
    static func rows(for favorites: [SharedFavorite]) -> [Row] {
        favorites.map { fav in
            Row(from: fav.fromCurrency, to: fav.toCurrency, value: fav.rate.map(formatRate) ?? "--")
        }
    }

    /// Two decimals from 1 up; below 1, four significant digits, so that
    /// 1 JPY → 0.006268 USD doesn't round to "0.01".
    static func formatRate(_ rate: Double) -> String {
        rate >= 1 ? String(format: "%.2f", rate) : String(format: "%.4g", rate)
    }
}
