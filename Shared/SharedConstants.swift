import Foundation

/// Constants shared between the main app and widget extension.
enum SharedConstants {
    static let appGroupID = "group.com.kanverta.shared"

    /// Currencies with zero decimal places (shared between iOS and watchOS).
    static let zeroDecimalCurrencies: Set<String> = [
        "JPY", "KRW", "VND", "IDR", "CLP", "ISK", "HUF", "TWD",
        "BIF", "CDF", "DJF", "GNF", "KMF", "MGA", "PYG", "RWF",
        "UGX", "VUV", "XAF", "XOF", "XPF",
    ]

    /// UserDefaults keys for widget data shared via App Group.
    enum WidgetKey {
        static let fromCurrency = "widget.fromCurrency"
        static let toCurrency = "widget.toCurrency"
        static let currentRate = "widget.currentRate"
        static let previousRate = "widget.previousRate"
        static let rateHistory = "widget.rateHistory"
        static let favorites = "widget.favorites"
        static let lastUpdated = "widget.lastUpdated"
    }

    /// UserDefaults keys for persisted conversion state (App Group).
    enum StateKey {
        static let lastCurrencyPair = "state.lastCurrencyPair"
        static let lastSuggestedCountryCode = "state.lastSuggestedCountryCode"
    }
}
