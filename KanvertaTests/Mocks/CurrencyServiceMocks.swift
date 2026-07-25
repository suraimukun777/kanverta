import Foundation
@testable import Kanverta

/// Configurable stub for `CurrencyServiceProtocol`. Returns rates from an
/// in-memory dictionary instead of hitting the network / SwiftData, so
/// `ConvertViewModel` tests can control exactly what a fetch/convert yields.
@MainActor
final class MockCurrencyService: CurrencyServiceProtocol {
    private let rates: [String: Double]

    var isOffline: Bool
    var lastUpdated: Date?

    /// Artificial delay before `convert(...)` resolves, so tests can
    /// exercise races between an in-flight conversion and the user
    /// changing state (A2/I2). Zero by default: no delay.
    private let convertDelayNanoseconds: UInt64

    private(set) var fetchLatestRatesCallCount = 0
    private(set) var convertCallCount = 0

    init(
        rates: [String: Double] = [:],
        isOffline: Bool = false,
        lastUpdated: Date? = nil,
        convertDelayNanoseconds: UInt64 = 0
    ) {
        self.rates = rates
        self.isOffline = isOffline
        self.lastUpdated = lastUpdated
        self.convertDelayNanoseconds = convertDelayNanoseconds
    }

    func fetchLatestRates(base: String) async throws -> [String: Double] {
        fetchLatestRatesCallCount += 1
        return rates
    }

    func convert(amount: Double, from: String, to: String) async throws -> CurrencyConversionResult {
        convertCallCount += 1
        if convertDelayNanoseconds > 0 {
            try? await Task.sleep(nanoseconds: convertDelayNanoseconds)
        }
        guard let rate = rates[to] else {
            throw AppError.invalidConversion("No rate for \(from) → \(to)")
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

    func supportedCurrencies() -> [CurrencyInfo] {
        CurrencyService.allCurrencies
    }
}
