import Foundation
import Observation
import OSLog

/// State of the exchange check tab: what the user typed, which currency of
/// the shared pair they hand over and which they receive, and the market
/// rate to judge against. The arithmetic itself is `ExchangeCheck`.
@MainActor
@Observable
final class ExchangeCheckViewModel {

    enum FeeUnit: CaseIterable, Hashable {
        case percent
        case fixedReceive
        case fixedGive
    }

    enum State: Equatable {
        /// No board number yet.
        case empty
        /// Crypto or metals: nobody changes those over a counter.
        case specialCurrency
        /// No mid-market rate for this pair (offline with no cache, or not loaded yet).
        case noMarketRate
        /// No reading of the board number is near the market.
        case rateMismatch
        case outcome(ExchangeCheck.Outcome, ExchangeCheck.Interpretation)
    }

    // MARK: - Input

    var boardText = "" {
        didSet {
            // Once a rate is typed, its direction must not change under the
            // user's hands (a late GPS fix would otherwise flip the roles and
            // read the same number the other way round).
            if !boardText.isEmpty, pinnedReceiveCode == nil {
                pinnedReceiveCode = receiveCurrency
            }
        }
    }
    var amountText = ""
    var feeText = ""
    var feeUnit: FeeUnit = .percent

    // MARK: - Pair and roles

    /// The conversion screen's view model. Its pair is shared: changing a
    /// currency here changes it there too.
    private let pair: ConvertViewModel
    private let service: CurrencyServiceProtocol

    /// The currency the user receives, once chosen (⇆, a picked currency, or
    /// typing a rate). Kept as a code, not as "top"/"bottom" of the pair, so
    /// swapping the pair on the conversion screen doesn't swap the roles here.
    /// Ignored while that currency is no longer in the pair.
    private var pinnedReceiveCode: String?

    /// Whether the top currency of the pair (`from`) is the one received.
    private var receivesFrom: Bool {
        if let code = pinnedReceiveCode {
            if code == pair.fromCurrency { return true }
            if code == pair.toCurrency { return false }
        }
        // Automatic: the GPS-detected local currency if it is in the pair,
        // else `from` (the conversion screen is mostly used local → home).
        if let gps = pair.gpsDetectedCurrency, gps == pair.toCurrency, gps != pair.fromCurrency {
            return false
        }
        return true
    }

    var receiveCurrency: String {
        receivesFrom ? pair.fromCurrency : pair.toCurrency
    }

    var giveCurrency: String {
        receivesFrom ? pair.toCurrency : pair.fromCurrency
    }

    init(pair: ConvertViewModel, service: CurrencyServiceProtocol) {
        self.pair = pair
        self.service = service
    }

    /// Flips which currency is handed over, for this tab only. The
    /// conversion screen's pair keeps its direction.
    func swapRoles() {
        pinnedReceiveCode = giveCurrency
    }

    func setReceiveCurrency(_ code: String) {
        if code == giveCurrency {
            // The other side's currency: just swap the roles, rather than
            // making both sides the same.
            swapRoles()
            return
        }
        replace(receiveCurrency, with: code)
        pinnedReceiveCode = code
    }

    func setGiveCurrency(_ code: String) {
        if code == receiveCurrency {
            swapRoles()
            return
        }
        let receive = receiveCurrency
        replace(giveCurrency, with: code)
        pinnedReceiveCode = receive
    }

    /// Writes `code` into the pair in place of `old`.
    private func replace(_ old: String, with code: String) {
        if old == pair.fromCurrency {
            pair.batchUpdate(from: code)
        } else {
            pair.batchUpdate(to: code)
        }
    }

    // MARK: - Market rate

    private struct MidRate {
        let rate: Double
        let updated: Date?
    }

    /// Fetched rates by "give>receive". Kept per pair so a slow fetch for one
    /// pair (e.g. after a quick ⇆ and back) can never replace the rate of the
    /// pair on screen.
    private var midRates: [String: MidRate] = [:]
    /// Fetches in flight per pair. A count, not a set: a cancelled fetch can
    /// end while a newer one for the same pair is still running.
    private var loadingCounts: [String: Int] = [:]

    private var pairKey: String { "\(giveCurrency)>\(receiveCurrency)" }

    var isLoadingMidRate: Bool { (loadingCounts[pairKey] ?? 0) > 0 }

    /// Receive per one give, only if it was fetched for the current pair.
    var midRate: Double? { midRates[pairKey]?.rate }

    var lastUpdated: Date? { midRates[pairKey]?.updated }

    func refreshMidRate() async {
        let give = giveCurrency
        let receive = receiveCurrency
        let key = pairKey
        guard !isSpecialPair else { return }
        loadingCounts[key, default: 0] += 1
        defer {
            let remaining = (loadingCounts[key] ?? 1) - 1
            loadingCounts[key] = remaining > 0 ? remaining : nil
        }
        do {
            let result = try await service.convert(amount: 1, from: give, to: receive)
            // A cancelled fetch (the pair changed, or the tab went away) may
            // still return: CurrencyService falls back to an expired cache
            // on any error, cancellation included. Don't store that.
            guard !Task.isCancelled, result.rate.isFinite, result.rate > 0 else { return }
            midRates[key] = MidRate(rate: result.rate, updated: service.lastUpdated ?? result.timestamp)
        } catch {
            Logger.currency.error("Exchange check: no mid rate for \(give)→\(receive): \(error.localizedDescription)")
        }
    }

    private var isSpecialPair: Bool {
        CurrencyService.specialCodes.contains(giveCurrency)
            || CurrencyService.specialCodes.contains(receiveCurrency)
    }

    // MARK: - Interpretation

    /// Which reading the user picked, remembered only for the same board
    /// number and pair.
    private var interpretationChoice: (key: String, index: Int)?

    private var interpretationKey: String {
        "\(boardText)|\(giveCurrency)|\(receiveCurrency)"
    }

    private var interpretations: [ExchangeCheck.Interpretation] {
        guard let x = Self.parseNumber(boardText), let midRate else { return [] }
        return ExchangeCheck.interpretations(boardNumber: x, midRate: midRate)
    }

    var interpretationCount: Int { interpretations.count }

    func cycleInterpretation() {
        let count = interpretations.count
        guard count > 1 else { return }
        let current = currentIndex
        interpretationChoice = (interpretationKey, (current + 1) % count)
    }

    private var currentIndex: Int {
        guard let choice = interpretationChoice, choice.key == interpretationKey else { return 0 }
        return choice.index
    }

    // MARK: - State

    var state: State {
        if isSpecialPair { return .specialCurrency }
        guard Self.parseNumber(boardText) != nil else { return .empty }
        guard let midRate else { return .noMarketRate }
        let candidates = interpretations
        guard !candidates.isEmpty else { return .rateMismatch }
        let interpretation = candidates[min(currentIndex, candidates.count - 1)]
        let outcome = ExchangeCheck.evaluate(
            boardRate: interpretation.rate,
            midRate: midRate,
            amount: Self.parseNumber(amountText),
            fee: fee
        )
        return .outcome(outcome, interpretation)
    }

    private var fee: ExchangeCheck.Fee {
        guard let value = Self.parseNumber(feeText) else { return .none }
        switch feeUnit {
        case .percent: return .percent(value)
        case .fixedReceive: return .fixedInReceive(value)
        case .fixedGive: return .fixedInGive(value)
        }
    }

    // MARK: - Parsing

    /// Reads a typed number whatever the decimal mark. `.decimalPad` only
    /// offers the device's own mark, so a lone "," or "." is the decimal
    /// point; when both appear, the later one is. Returns nil unless the
    /// result is finite and positive.
    /// `value` written out in plain decimals (never "6.7e-05"), in a form
    /// `parseNumber` reads back. For UI tests that type the market rate.
    static func plainNumber(_ value: Double) -> String {
        var text = String(format: "%.12f", value)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    static func parseNumber(_ text: String) -> Double? {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        let lastComma = s.lastIndex(of: ",")
        let lastDot = s.lastIndex(of: ".")
        if let lastComma, let lastDot {
            if lastComma > lastDot {
                s = s.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                s = s.replacingOccurrences(of: ",", with: "")
            }
        } else if lastComma != nil {
            s = s.replacingOccurrences(of: ",", with: ".")
        }
        guard s.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }),
              s.filter({ $0 == "." }).count <= 1,
              let value = Double(s), value.isFinite, value > 0 else { return nil }
        return value
    }
}
