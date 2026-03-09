import Foundation
import OSLog

// MARK: - Watch Currency Data

struct WatchCurrencyInfo: Identifiable, Hashable {
    let code: String
    let name: String
    let flagEmoji: String
    let symbol: String

    var id: String { code }
}

// MARK: - API Responses

private struct ExchangeRateAPIResponse: Decodable {
    let result: String
    let base_code: String
    let rates: [String: Double]
}

private struct FrankfurterResponse: Decodable {
    let base: String
    let rates: [String: Double]
}

// MARK: - WatchCurrencyService

final class WatchCurrencyService: ObservableObject {
    private let session: URLSession
    private let logger = Logger(subsystem: "com.kanverta.watch", category: "CurrencyService")

    private static let exchangeRateAPIBaseURL = "https://open.er-api.com/v6/latest"
    private static let frankfurterBaseURL = "https://api.frankfurter.app"
    // Cache keys: use SharedConstants.WidgetKey for the base currency (shared concept),
    // keep watch-specific keys for rate data and timestamp to avoid type conflicts with widget data.
    private static let cacheKey = "watch.cachedRates"
    private static let cacheTimestampKey = "watch.cacheTimestamp"
    private static let cacheBaseKey = SharedConstants.WidgetKey.fromCurrency
    private static let cacheExpirationSeconds: TimeInterval = 3600

    private var defaults: UserDefaults? {
        UserDefaults(suiteName: SharedConstants.appGroupID)
    }

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        self.session = URLSession(configuration: config)
    }

    // MARK: - Fetch Rates

    func fetchRates(base: String) async throws -> [String: Double] {
        // Check cache first
        if let cached = loadCachedRates(base: base) {
            return cached
        }

        // Try ExchangeRate-API first, fall back to Frankfurter
        do {
            let rates = try await fetchFromExchangeRateAPI(base: base)
            saveCachedRates(rates, base: base)
            logger.info("Fetched \(rates.count) rates for \(base) from ExchangeRate-API")
            return rates
        } catch {
            logger.warning("ExchangeRate-API failed: \(error.localizedDescription), trying Frankfurter")
            let rates = try await fetchFromFrankfurter(base: base)
            saveCachedRates(rates, base: base)
            logger.info("Fetched \(rates.count) rates for \(base) from Frankfurter")
            return rates
        }
    }

    private func fetchFromExchangeRateAPI(base: String) async throws -> [String: Double] {
        let urlString = "\(Self.exchangeRateAPIBaseURL)/\(base)"
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }

        let (data, response) = try await session.data(from: url)

        if let httpResponse = response as? HTTPURLResponse,
           !(200...299).contains(httpResponse.statusCode) {
            throw URLError(.badServerResponse)
        }

        let decoded = try JSONDecoder().decode(ExchangeRateAPIResponse.self, from: data)
        guard decoded.result == "success" else {
            throw URLError(.badServerResponse)
        }
        return decoded.rates
    }

    private func fetchFromFrankfurter(base: String) async throws -> [String: Double] {
        let urlString = "\(Self.frankfurterBaseURL)/latest?from=\(base)"
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }

        let (data, response) = try await session.data(from: url)

        if let httpResponse = response as? HTTPURLResponse,
           !(200...299).contains(httpResponse.statusCode) {
            throw URLError(.badServerResponse)
        }

        let decoded = try JSONDecoder().decode(FrankfurterResponse.self, from: data)
        return decoded.rates
    }

    // MARK: - Cache

    private func loadCachedRates(base: String) -> [String: Double]? {
        guard let defaults,
              let cachedBase = defaults.string(forKey: Self.cacheBaseKey),
              cachedBase == base,
              let data = defaults.data(forKey: Self.cacheKey),
              let timestamp = defaults.object(forKey: Self.cacheTimestampKey) as? Date else {
            return nil
        }

        guard Date().timeIntervalSince(timestamp) < Self.cacheExpirationSeconds else {
            return nil
        }

        return try? JSONDecoder().decode([String: Double].self, from: data)
    }

    private func saveCachedRates(_ rates: [String: Double], base: String) {
        guard let defaults,
              let data = try? JSONEncoder().encode(rates) else { return }
        defaults.set(data, forKey: Self.cacheKey)
        defaults.set(Date(), forKey: Self.cacheTimestampKey)
        defaults.set(base, forKey: Self.cacheBaseKey)
    }

    // MARK: - Currency List

    private struct CurrencyJSON: Decodable {
        let code: String
        let name: String
        let flag: String
        let symbol: String
    }

    static let popularCurrencies: [WatchCurrencyInfo] = {
        guard let url = Bundle.main.url(forResource: "CurrencyData", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let items = try? JSONDecoder().decode([CurrencyJSON].self, from: data) else {
            return defaultCurrencies
        }

        let popularCodes: Set<String> = [
            "USD", "EUR", "JPY", "GBP", "AUD", "CAD", "CHF", "CNY",
            "HKD", "NZD", "SEK", "KRW", "SGD", "NOK", "MXN",
            "INR", "THB", "TWD", "ZAR", "BRL"
        ]

        return items
            .filter { popularCodes.contains($0.code) }
            .map { WatchCurrencyInfo(code: $0.code, name: $0.name, flagEmoji: $0.flag, symbol: $0.symbol) }
            .sorted { $0.code < $1.code }
    }()

    static let currencyByCode: [String: WatchCurrencyInfo] = {
        guard let url = Bundle.main.url(forResource: "CurrencyData", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let items = try? JSONDecoder().decode([CurrencyJSON].self, from: data) else {
            return Dictionary(uniqueKeysWithValues: defaultCurrencies.map { ($0.code, $0) })
        }
        return Dictionary(uniqueKeysWithValues: items.map {
            ($0.code, WatchCurrencyInfo(code: $0.code, name: $0.name, flagEmoji: $0.flag, symbol: $0.symbol))
        })
    }()

    static func currencyInfo(for code: String) -> WatchCurrencyInfo {
        currencyByCode[code]
            ?? WatchCurrencyInfo(code: code, name: code, flagEmoji: "🏳️", symbol: code)
    }

    private static let defaultCurrencies: [WatchCurrencyInfo] = [
        WatchCurrencyInfo(code: "AUD", name: "Australian Dollar", flagEmoji: "🇦🇺", symbol: "A$"),
        WatchCurrencyInfo(code: "BRL", name: "Brazilian Real", flagEmoji: "🇧🇷", symbol: "R$"),
        WatchCurrencyInfo(code: "CAD", name: "Canadian Dollar", flagEmoji: "🇨🇦", symbol: "C$"),
        WatchCurrencyInfo(code: "CHF", name: "Swiss Franc", flagEmoji: "🇨🇭", symbol: "CHF"),
        WatchCurrencyInfo(code: "CNY", name: "Chinese Yuan", flagEmoji: "🇨🇳", symbol: "¥"),
        WatchCurrencyInfo(code: "EUR", name: "Euro", flagEmoji: "🇪🇺", symbol: "€"),
        WatchCurrencyInfo(code: "GBP", name: "British Pound", flagEmoji: "🇬🇧", symbol: "£"),
        WatchCurrencyInfo(code: "HKD", name: "Hong Kong Dollar", flagEmoji: "🇭🇰", symbol: "HK$"),
        WatchCurrencyInfo(code: "INR", name: "Indian Rupee", flagEmoji: "🇮🇳", symbol: "₹"),
        WatchCurrencyInfo(code: "JPY", name: "Japanese Yen", flagEmoji: "🇯🇵", symbol: "¥"),
        WatchCurrencyInfo(code: "KRW", name: "South Korean Won", flagEmoji: "🇰🇷", symbol: "₩"),
        WatchCurrencyInfo(code: "MXN", name: "Mexican Peso", flagEmoji: "🇲🇽", symbol: "$"),
        WatchCurrencyInfo(code: "NOK", name: "Norwegian Krone", flagEmoji: "🇳🇴", symbol: "kr"),
        WatchCurrencyInfo(code: "NZD", name: "New Zealand Dollar", flagEmoji: "🇳🇿", symbol: "NZ$"),
        WatchCurrencyInfo(code: "SEK", name: "Swedish Krona", flagEmoji: "🇸🇪", symbol: "kr"),
        WatchCurrencyInfo(code: "SGD", name: "Singapore Dollar", flagEmoji: "🇸🇬", symbol: "S$"),
        WatchCurrencyInfo(code: "THB", name: "Thai Baht", flagEmoji: "🇹🇭", symbol: "฿"),
        WatchCurrencyInfo(code: "TWD", name: "New Taiwan Dollar", flagEmoji: "🇹🇼", symbol: "NT$"),
        WatchCurrencyInfo(code: "USD", name: "US Dollar", flagEmoji: "🇺🇸", symbol: "$"),
        WatchCurrencyInfo(code: "ZAR", name: "South African Rand", flagEmoji: "🇿🇦", symbol: "R"),
    ]
}
