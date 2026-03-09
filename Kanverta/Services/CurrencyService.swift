import Foundation
import SwiftData
import OSLog

// MARK: - Data Transfer Objects

struct CurrencyConversionResult: Sendable {
    let fromAmount: Double
    let toAmount: Double
    let fromCurrency: String
    let toCurrency: String
    let rate: Double
    let timestamp: Date
}

struct CurrencyInfo: Identifiable, Hashable, Sendable {
    let code: String
    let name: String
    let flagEmoji: String
    let symbol: String

    var id: String { code }
}

struct RateDataPoint: Identifiable, Sendable {
    let date: Date
    let rate: Double

    var id: Date { date }
}

// MARK: - Protocol

@MainActor
protocol CurrencyServiceProtocol {
    func fetchLatestRates(base: String) async throws -> [String: Double]
    func convert(amount: Double, from: String, to: String) async throws -> CurrencyConversionResult
    func supportedCurrencies() -> [CurrencyInfo]
    var isOffline: Bool { get }
    var lastUpdated: Date? { get }
}

// MARK: - API Responses

private struct ExchangeRateAPIResponse: Decodable {
    let result: String
    let base_code: String
    let rates: [String: Double]
}

private struct FrankfurterLatestResponse: Decodable {
    let amount: Double?
    let base: String
    let date: String?
    let rates: [String: Double]
}

private struct CoinGeckoExchangeRatesResponse: Decodable {
    let rates: [String: CoinGeckoRate]

    struct CoinGeckoRate: Decodable {
        let name: String
        let unit: String
        let value: Double
        let type: String
    }
}

// MARK: - CurrencyService

@MainActor
final class CurrencyService: CurrencyServiceProtocol {
    private let session: URLSession
    private let modelContainer: ModelContainer
    private let networkMonitor: NetworkMonitor?
    private let logger = Logger.currency

    private(set) var isOffline: Bool = false
    private(set) var lastUpdated: Date?

    private var cachedRates: [String: [String: Double]] = [:]

    init(modelContainer: ModelContainer, networkMonitor: NetworkMonitor? = nil) {
        self.session = URLSession.shared
        self.modelContainer = modelContainer
        self.networkMonitor = networkMonitor ?? DIContainer.shared.resolveOptional(NetworkMonitor.self)
    }

    // MARK: - Fetch Latest Rates

    func fetchLatestRates(base: String) async throws -> [String: Double] {
        // Check valid cache
        let context = modelContainer.mainContext
        let cacheHours = AppConstants.Limits.cacheExpirationHours
        let cutoff = Calendar.current.date(byAdding: .hour, value: -cacheHours, to: Date()) ?? Date()

        let descriptor = FetchDescriptor<CachedExchangeRate>(
            predicate: #Predicate<CachedExchangeRate> {
                $0.baseCurrency == base &&
                $0.isHistorical == false &&
                $0.fetchedAt > cutoff
            }
        )

        let cached: [CachedExchangeRate]
        do {
            cached = try context.fetch(descriptor)
        } catch {
            logger.error("Failed to fetch cached rates: \(error.localizedDescription)")
            cached = []
        }
        let cacheResult: (rates: [String: Double], updatedAt: Date?)? = if !cached.isEmpty {
            (cached.reduce(into: [String: Double]()) { $0[$1.targetCurrency] = $1.rate }, cached.first?.fetchedAt)
        } else {
            nil
        }

        if let cacheResult {
            lastUpdated = cacheResult.updatedAt
            cachedRates[base] = cacheResult.rates
            isOffline = false
            return cacheResult.rates
        }

        // Offline-first: skip network when disconnected and use any cached data
        if let monitor = networkMonitor, !monitor.isConnected {
            let offlineResult = fetchExpiredCache(base: base)
            if let offlineResult {
                lastUpdated = offlineResult.updatedAt
                cachedRates[base] = offlineResult.rates
                isOffline = true
                logger.info("Offline: using cached rates for \(base) from \(offlineResult.updatedAt?.description ?? "unknown")")
                return offlineResult.rates
            }
            throw AppError.networkUnavailable
        }

        // Try ExchangeRate-API first, then Frankfurter as fallback
        do {
            let rates = try await fetchFromExchangeRateAPI(base: base)
            return rates
        } catch {
            logger.info("ExchangeRate-API failed (\(error.localizedDescription)), trying Frankfurter fallback")
            do {
                let rates = try await fetchFromFrankfurter(base: base)
                return rates
            } catch {
                logger.error("Both APIs failed: \(error.localizedDescription)")
                isOffline = true

                // Fallback to expired cache
                if let fallbackResult = fetchExpiredCache(base: base) {
                    lastUpdated = fallbackResult.updatedAt
                    cachedRates[base] = fallbackResult.rates
                    return fallbackResult.rates
                }

                throw AppError.networkUnavailable
            }
        }
    }

    // MARK: - HTTP Validation

    private func validateHTTPResponse(_ response: URLResponse, apiName: String) throws {
        guard let httpResponse = response as? HTTPURLResponse else { return }
        if httpResponse.statusCode == 429 {
            throw AppError.rateLimitExceeded
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw AppError.apiError("\(apiName) HTTP \(httpResponse.statusCode)")
        }
    }

    // MARK: - ExchangeRate-API (Primary)

    private func fetchFromExchangeRateAPI(base: String) async throws -> [String: Double] {
        let urlString = "\(AppConstants.API.exchangeRateAPIBaseURL)/latest/\(base)"
        guard let url = URL(string: urlString) else {
            throw AppError.apiError("Invalid ExchangeRate-API URL")
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = AppConstants.API.requestTimeoutSeconds

        let (data, response) = try await session.data(for: request)
        try validateHTTPResponse(response, apiName: "ExchangeRate-API")

        let decoded = try JSONDecoder().decode(ExchangeRateAPIResponse.self, from: data)
        guard decoded.result == "success" else {
            throw AppError.apiError("ExchangeRate-API returned: \(decoded.result)")
        }

        let rates = decoded.rates
        let now = Date()

        persistRates(rates, base: base, fetchedAt: now, nextUpdate: nil)

        lastUpdated = now
        isOffline = false
        cachedRates[base] = rates
        trimCachedRatesIfNeeded()
        logger.info("Fetched \(rates.count) rates from ExchangeRate-API for \(base)")
        return rates
    }

    // MARK: - Frankfurter API (Fallback)

    private func fetchFromFrankfurter(base: String) async throws -> [String: Double] {
        let urlString = "\(AppConstants.API.frankfurterBaseURL)/latest?from=\(base)"
        guard let url = URL(string: urlString) else {
            throw AppError.apiError("Invalid Frankfurter URL")
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = AppConstants.API.requestTimeoutSeconds

        let (data, response) = try await session.data(for: request)
        try validateHTTPResponse(response, apiName: "Frankfurter")

        let decoded = try JSONDecoder().decode(FrankfurterLatestResponse.self, from: data)
        let rates = decoded.rates
        let now = Date()

        persistRates(rates, base: base, fetchedAt: now, nextUpdate: nil)

        lastUpdated = now
        isOffline = false
        cachedRates[base] = rates
        trimCachedRatesIfNeeded()
        logger.info("Fetched \(rates.count) rates from Frankfurter for \(base)")
        return rates
    }

    // MARK: - Crypto & Metals

    static let cryptoCodes: Set<String> = ["BTC", "ETH", "BNB", "XRP", "SOL", "DOT", "ADA", "AVAX", "DOGE", "MATIC"]
    static let metalCodes: Set<String> = ["XAU", "XAG"]
    static let specialCodes: Set<String> = cryptoCodes.union(metalCodes)

    private static let coinGeckoIdMap: [String: String] = [
        "BTC": "btc", "ETH": "eth", "BNB": "bnb", "XRP": "xrp", "SOL": "sol",
        "DOT": "dot", "ADA": "ada", "AVAX": "avax", "DOGE": "doge", "MATIC": "matic",
        "XAU": "xau", "XAG": "xag"
    ]

    // MARK: - Convert

    func convert(amount: Double, from: String, to: String) async throws -> CurrencyConversionResult {
        let fromIsSpecial = Self.specialCodes.contains(from)
        let toIsSpecial = Self.specialCodes.contains(to)

        let rate: Double

        if fromIsSpecial || toIsSpecial {
            rate = try await fetchCoinGeckoRate(from: from, to: to)
        } else {
            let rates = try await fetchLatestRates(base: from)
            guard let r = rates[to] else {
                throw AppError.invalidConversion("No rate for \(from) → \(to)")
            }
            rate = r
        }

        guard rate.isFinite, rate > 0 else {
            throw AppError.invalidConversion("Invalid rate for \(from) → \(to)")
        }

        return CurrencyConversionResult(
            fromAmount: amount,
            toAmount: amount * rate,
            fromCurrency: from,
            toCurrency: to,
            rate: rate,
            timestamp: Date()
        )
    }

    // MARK: - CoinGecko API (Crypto & Metals)

    private func fetchCoinGeckoRate(from: String, to: String) async throws -> Double {
        let urlString = "\(AppConstants.API.coinGeckoBaseURL)/exchange_rates"
        guard let url = URL(string: urlString) else {
            throw AppError.apiError("Invalid CoinGecko URL")
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = AppConstants.API.requestTimeoutSeconds

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
            try validateHTTPResponse(response, apiName: "CoinGecko")
        } catch {
            logger.error("CoinGecko request failed: \(error.localizedDescription)")
            if let cached = fetchCoinGeckoCachedRate(from: from, to: to) {
                logger.info("Using cached CoinGecko rate \(from)→\(to): \(cached)")
                return cached
            }
            throw error
        }

        let decoded = try JSONDecoder().decode(CoinGeckoExchangeRatesResponse.self, from: data)

        // CoinGecko returns all rates relative to BTC
        // rate.value = how many units of that currency per 1 BTC
        let fromKey = Self.coinGeckoIdMap[from] ?? from.lowercased()
        let toKey = Self.coinGeckoIdMap[to] ?? to.lowercased()

        guard let fromRate = decoded.rates[fromKey]?.value else {
            throw AppError.invalidConversion("CoinGecko: no rate for \(from)")
        }
        guard let toRate = decoded.rates[toKey]?.value else {
            throw AppError.invalidConversion("CoinGecko: no rate for \(to)")
        }

        // Cross rate: (toRate / fromRate) gives how many "to" units per 1 "from" unit
        guard fromRate > 0 else {
            throw AppError.invalidConversion("CoinGecko: zero rate for \(from)")
        }
        let crossRate = toRate / fromRate
        logger.info("CoinGecko rate \(from)→\(to): \(crossRate)")

        persistRates([to: crossRate], base: from, fetchedAt: Date(), nextUpdate: nil)

        return crossRate
    }

    // MARK: - CoinGecko Cache Fallback

    private func fetchCoinGeckoCachedRate(from: String, to: String) -> Double? {
        let context = modelContainer.mainContext
        let descriptor = FetchDescriptor<CachedExchangeRate>(
            predicate: #Predicate<CachedExchangeRate> {
                $0.baseCurrency == from &&
                $0.targetCurrency == to &&
                $0.isHistorical == false
            },
            sortBy: [SortDescriptor(\.fetchedAt, order: .reverse)]
        )
        let cached: [CachedExchangeRate]
        do {
            cached = try context.fetch(descriptor)
        } catch {
            logger.error("Failed to fetch CoinGecko cached rate: \(error.localizedDescription)")
            return nil
        }
        guard let first = cached.first else {
            return nil
        }
        isOffline = true
        lastUpdated = first.fetchedAt
        return first.rate
    }

    // MARK: - Supported Currencies

    func supportedCurrencies() -> [CurrencyInfo] {
        CurrencyService.allCurrencies
    }

    // MARK: - In-Memory Cache Limit

    private func trimCachedRatesIfNeeded() {
        if cachedRates.count > AppConstants.Limits.maxCachedBases {
            if let firstKey = cachedRates.keys.first {
                cachedRates.removeValue(forKey: firstKey)
            }
        }
    }

    // MARK: - Expired Cache Fallback

    private func fetchExpiredCache(base: String) -> (rates: [String: Double], updatedAt: Date?)? {
        let context = modelContainer.mainContext
        let descriptor = FetchDescriptor<CachedExchangeRate>(
            predicate: #Predicate<CachedExchangeRate> {
                $0.baseCurrency == base && $0.isHistorical == false
            },
            sortBy: [SortDescriptor(\.fetchedAt, order: .reverse)]
        )
        let fallback: [CachedExchangeRate]
        do {
            fallback = try context.fetch(descriptor)
        } catch {
            logger.error("Failed to fetch expired cache: \(error.localizedDescription)")
            return nil
        }
        guard !fallback.isEmpty else { return nil }
        let rates = fallback.reduce(into: [String: Double]()) { $0[$1.targetCurrency] = $1.rate }
        return (rates, fallback.first?.fetchedAt)
    }

    // MARK: - Persistence

    private func persistRates(_ rates: [String: Double], base: String, fetchedAt: Date, nextUpdate: Date?) {
        let context = modelContainer.mainContext

        // Delete old cache for this base
        let oldDescriptor = FetchDescriptor<CachedExchangeRate>(
            predicate: #Predicate<CachedExchangeRate> {
                $0.baseCurrency == base && $0.isHistorical == false
            }
        )
        do {
            let oldEntries = try context.fetch(oldDescriptor)
            for entry in oldEntries {
                context.delete(entry)
            }
            // Save deletions before inserting new entries to prevent duplicates
            do {
                try context.save()
            } catch {
                logger.error("Failed to save after deleting old cache: \(error.localizedDescription)")
            }
        } catch {
            logger.error("Failed to fetch old cache entries: \(error.localizedDescription)")
        }

        // Insert new
        for (target, rate) in rates {
            let cached = CachedExchangeRate(
                base: base,
                target: target,
                rate: rate,
                fetchedAt: fetchedAt,
                nextUpdateAt: nextUpdate,
                isHistorical: false,
                historicalDate: nil
            )
            context.insert(cached)
        }

        do {
            try context.save()
        } catch {
            logger.error("Failed to save context: \(error.localizedDescription)")
        }
    }

    // MARK: - JSON-backed Currency Data

    private struct CurrencyJSON: Decodable {
        let code: String
        let name: String
        let flag: String
        let symbol: String
        let region: String
    }

    static let allCurrencies: [CurrencyInfo] = {
        guard let url = Bundle.main.url(forResource: "CurrencyData", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let items = try? JSONDecoder().decode([CurrencyJSON].self, from: data) else {
            return defaultCurrencies
        }
        return items.map { CurrencyInfo(code: $0.code, name: $0.name, flagEmoji: $0.flag, symbol: $0.symbol) }
    }()

    static let currencyRegions: [(name: String, codes: [String])] = {
        guard let url = Bundle.main.url(forResource: "CurrencyData", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let items = try? JSONDecoder().decode([CurrencyJSON].self, from: data) else {
            return [(String(localized: "region.popular"), ["USD", "EUR", "JPY", "GBP"])]
        }

        let popular = ["USD", "EUR", "JPY", "GBP", "AUD", "CAD", "CHF", "CNY", "KRW", "INR"]
        let regionMap: [String: String] = [
            "americas": String(localized: "region.americas"),
            "europe": String(localized: "region.europe"),
            "asia": String(localized: "region.asia"),
            "middle_east": String(localized: "region.middleEast"),
            "africa": String(localized: "region.africa"),
            "caribbean": String(localized: "region.caribbean"),
            "pacific": String(localized: "region.pacific"),
            "crypto": String(localized: "region.crypto"),
            "metals": String(localized: "region.metals"),
            "other": String(localized: "region.other")
        ]

        var groups: [(String, [String])] = [(String(localized: "region.popular"), popular)]
        var regionCodes: [String: [String]] = [:]
        for item in items {
            regionCodes[item.region, default: []].append(item.code)
        }
        for (key, name) in regionMap.sorted(by: { $0.value < $1.value }) {
            if let codes = regionCodes[key] {
                groups.append((name, codes))
            }
        }
        return groups
    }()

    static let currencyByCode: [String: CurrencyInfo] = {
        Dictionary(uniqueKeysWithValues: allCurrencies.map { ($0.code, $0) })
    }()

    static func currencyInfo(for code: String) -> CurrencyInfo {
        currencyByCode[code]
            ?? CurrencyInfo(code: code, name: code, flagEmoji: "🏳️", symbol: code)
    }

    // Fallback if JSON fails to load
    private static let defaultCurrencies: [CurrencyInfo] = [
        CurrencyInfo(code: "USD", name: "US Dollar", flagEmoji: "🇺🇸", symbol: "$"),
        CurrencyInfo(code: "EUR", name: "Euro", flagEmoji: "🇪🇺", symbol: "€"),
        CurrencyInfo(code: "JPY", name: "Japanese Yen", flagEmoji: "🇯🇵", symbol: "¥"),
        CurrencyInfo(code: "GBP", name: "British Pound", flagEmoji: "🇬🇧", symbol: "£"),
    ]
}
