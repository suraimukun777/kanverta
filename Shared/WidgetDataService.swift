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

    /// A rate the widget fetched itself for the pair it shows. Ignored if the
    /// pair has changed since (the app converted something else meanwhile).
    /// A new value moves the old one to "previous" and joins the history; an
    /// unchanged one only marks the data as fresh.
    static func applyFetchedRate(_ rate: Double, from: String, to: String, now: Date = Date()) {
        guard let defaults, rate.isFinite, rate > 0,
              defaults.string(forKey: Key.fromCurrency) ?? "USD" == from,
              defaults.string(forKey: Key.toCurrency) ?? "JPY" == to else { return }
        let current = defaults.double(forKey: Key.currentRate)
        if current != rate {
            if current > 0 { defaults.set(current, forKey: Key.previousRate) }
            defaults.set(rate, forKey: Key.currentRate)
            appendToHistory(rate, in: defaults)
        }
        defaults.set(now.timeIntervalSince1970, forKey: Key.lastUpdated)
    }

    /// When the widget's rate was last saved by the app or fetched, or nil.
    static func lastUpdated() -> Date? {
        guard let timestamp = defaults?.double(forKey: Key.lastUpdated), timestamp > 0 else { return nil }
        return Date(timeIntervalSince1970: timestamp)
    }

    private static func appendToHistory(_ rate: Double, in defaults: UserDefaults) {
        var history = defaults.array(forKey: Key.rateHistory) as? [Double] ?? []
        history.append(rate)
        if history.count > 10 { history = Array(history.suffix(10)) }
        defaults.set(history, forKey: Key.rateHistory)
    }

    static func saveConversion(from: String, to: String, rate: Double, previousRate: Double?) {
        guard let defaults else { return }
        defaults.set(from, forKey: Key.fromCurrency)
        defaults.set(to, forKey: Key.toCurrency)
        defaults.set(rate, forKey: Key.currentRate)
        if let prev = previousRate {
            defaults.set(prev, forKey: Key.previousRate)
        }
        defaults.set(Date().timeIntervalSince1970, forKey: Key.lastUpdated)

        appendToHistory(rate, in: defaults)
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

    static func loadLockScreen() -> LockScreenData {
        guard let defaults else { return .placeholder }
        let from = defaults.string(forKey: Key.fromCurrency) ?? "USD"
        let to = defaults.string(forKey: Key.toCurrency) ?? "JPY"
        let rate = defaults.double(forKey: Key.currentRate)
        return LockScreenData(
            pair: "\(from)/\(to)",
            rate: rate > 0 ? WidgetRateFormat.format(rate) : "--"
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

struct LockScreenData {
    let pair: String
    let rate: String

    static let placeholder = LockScreenData(pair: "USD/JPY", rate: "--")
}

/// How the widgets write a rate.
enum WidgetRateFormat {
    /// Two decimals from 1 up; below 1, four significant digits, so that
    /// 1 JPY → 0.006268 USD doesn't round to "0.01".
    static func format(_ rate: Double) -> String {
        rate >= 1 ? String(format: "%.2f", rate) : String(format: "%.4g", rate)
    }
}

/// Vertical scale of the Rate Tracker chart. The axis spans at least 1% of
/// the rate, so a change of a few hundredths stays a near-flat line instead
/// of swinging from bottom to top as if the rate had moved a lot.
enum WidgetChartScale {
    static let minimumSpan = 0.01

    /// Height of `value` in the chart of `values`: 0 is the bottom, 1 the top.
    static func position(of value: Double, in values: [Double]) -> Double {
        guard let low = values.min(), let high = values.max() else { return 0.5 }
        let mid = (low + high) / 2
        let span = max(high - low, abs(mid) * minimumSpan)
        guard span > 0 else { return 0.5 }
        return (value - (mid - span / 2)) / span
    }
}
