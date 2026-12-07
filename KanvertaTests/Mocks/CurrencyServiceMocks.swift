import Foundation
@testable import Kanverta

/// Lets a test hold a specific mock `convert(...)` call open and release it
/// on demand, instead of picking a delay long enough to "probably" lose a
/// race against another call (I-1/M-2: a fixed-sleep race is not guaranteed
/// under CI contention, and a passing one is not evidence the ordering it's
/// meant to test actually held). One `Gate` per call whose completion order
/// a test needs to control deterministically.
actor Gate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    /// Suspends until `open()` is called (or returns immediately if it
    /// already was).
    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    /// Releases this call (and any future one that checks the same gate).
    func open() {
        isOpen = true
        let pending = waiters
        waiters = []
        for continuation in pending {
            continuation.resume()
        }
    }
}

/// Configurable stub for `CurrencyServiceProtocol`. Returns rates from an
/// in-memory dictionary instead of hitting the network / SwiftData, so
/// `ConvertViewModel` tests can control exactly what a fetch/convert yields.
///
/// C1/I-A review finding: the original version of this mock ignored `base`
/// entirely and always returned the same flat `rates` dictionary, and had no
/// way to throw. That made it impossible to write a test distinguishing "the
/// service returned data for the currently-displayed pair" from "the service
/// returned data for some other pair" or "the service failed" — exactly the
/// distinction `ConvertViewModel.refreshRate()`'s stale-rate bug hinges on.
/// `ratesByBase` / `throwingBases` / `errorToThrow` close that gap while
/// leaving the old `rates:`-only call sites working unchanged (any base not
/// present in `ratesByBase` falls back to the flat `rates` dictionary, same
/// as before).
@MainActor
final class MockCurrencyService: CurrencyServiceProtocol {
    /// Fallback rates for any base not present in `ratesByBase`. Existing
    /// tests that only pass `rates:` keep their old base-agnostic behavior.
    private let defaultRates: [String: Double]
    /// Per-base overrides, so a test can prove a fetch used the right base
    /// (or catch one that used the wrong one).
    private let ratesByBase: [String: [String: Double]]
    /// Bases (or `from` currencies, for `convert`) that should throw
    /// `errorToThrow` instead of returning rates.
    private let throwingBases: Set<String>
    /// If set, every call throws this regardless of `throwingBases`.
    private let errorToThrow: Error?

    var isOffline: Bool
    var lastUpdated: Date?

    /// Artificial delay before `convert(...)` resolves, so tests can
    /// exercise races between an in-flight conversion and the user
    /// changing state (A2/I2). Zero by default: no delay.
    private let convertDelayNanoseconds: UInt64
    /// Same idea, for `fetchLatestRates(...)` — needed to reproduce the
    /// I-A race against code that (pre-fix) calls `fetchLatestRates`
    /// directly from `refreshRate()` instead of routing through `convert`.
    private let fetchLatestRatesDelayNanoseconds: UInt64
    /// Per-`from` gates: if a `Gate` is registered for a given `from`,
    /// `convert(from:)` suspends on it (after recording the call) until the
    /// test opens it. This is what lets an I-1 regression test prove "the
    /// overtaken call was still in flight when the newer one finished" by
    /// construction, rather than by a delay the newer call's completion
    /// merely needs to outrun.
    private let convertGates: [String: Gate]
    /// Like `convertGates`, but one gate per call, in call order: the first
    /// `convert(from:)` waits on the first gate, the second on the second.
    /// Lets a test finish two overlapping calls for the same pair one at a time.
    private var convertGateQueues: [String: [Gate]]

    private(set) var fetchLatestRatesCallCount = 0
    private(set) var convertCallCount = 0
    private(set) var requestedBases: [String] = []

    init(
        rates: [String: Double] = [:],
        ratesByBase: [String: [String: Double]] = [:],
        throwingBases: Set<String> = [],
        errorToThrow: Error? = nil,
        isOffline: Bool = false,
        lastUpdated: Date? = nil,
        convertDelayNanoseconds: UInt64 = 0,
        fetchLatestRatesDelayNanoseconds: UInt64 = 0,
        convertGates: [String: Gate] = [:],
        convertGateQueues: [String: [Gate]] = [:]
    ) {
        self.defaultRates = rates
        self.ratesByBase = ratesByBase
        self.throwingBases = throwingBases
        self.errorToThrow = errorToThrow
        self.isOffline = isOffline
        self.lastUpdated = lastUpdated
        self.convertDelayNanoseconds = convertDelayNanoseconds
        self.fetchLatestRatesDelayNanoseconds = fetchLatestRatesDelayNanoseconds
        self.convertGates = convertGates
        self.convertGateQueues = convertGateQueues
    }

    private func rates(for base: String) -> [String: Double] {
        ratesByBase[base] ?? defaultRates
    }

    private func shouldThrow(for base: String) -> Bool {
        errorToThrow != nil || throwingBases.contains(base)
    }

    func fetchLatestRates(base: String) async throws -> [String: Double] {
        fetchLatestRatesCallCount += 1
        requestedBases.append(base)
        if fetchLatestRatesDelayNanoseconds > 0 {
            try? await Task.sleep(nanoseconds: fetchLatestRatesDelayNanoseconds)
        }
        if shouldThrow(for: base) {
            throw errorToThrow ?? AppError.networkUnavailable
        }
        return rates(for: base)
    }

    func convert(amount: Double, from: String, to: String) async throws -> CurrencyConversionResult {
        convertCallCount += 1
        if let gate = convertGates[from] {
            await gate.wait()
        }
        if var queue = convertGateQueues[from], !queue.isEmpty {
            let gate = queue.removeFirst()
            convertGateQueues[from] = queue
            await gate.wait()
        }
        if convertDelayNanoseconds > 0 {
            try? await Task.sleep(nanoseconds: convertDelayNanoseconds)
        }
        if shouldThrow(for: from) {
            throw errorToThrow ?? AppError.networkUnavailable
        }
        guard let rate = rates(for: from)[to] else {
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
