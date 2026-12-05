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

    var boardText = ""
    var amountText = ""
    var feeText = ""
    var feeUnit: FeeUnit = .percent

    // MARK: - Pair and roles

    /// The conversion screen's view model. Its pair is shared: changing a
    /// currency here changes it there too.
    private let pair: ConvertViewModel
    private let service: CurrencyServiceProtocol

    private enum Slot { case from, to }

    /// Which slot of the pair is received. nil = decide automatically: the
    /// GPS-detected local currency if it is in the pair, else `from` (the
    /// conversion screen is mostly used local → home).
    private var receiveSlot: Slot?

    private var effectiveReceiveSlot: Slot {
        if let receiveSlot { return receiveSlot }
        if let gps = pair.gpsDetectedCurrency, gps == pair.toCurrency, gps != pair.fromCurrency {
            return .to
        }
        return .from
    }

    var receiveCurrency: String {
        effectiveReceiveSlot == .from ? pair.fromCurrency : pair.toCurrency
    }

    var giveCurrency: String {
        effectiveReceiveSlot == .from ? pair.toCurrency : pair.fromCurrency
    }

    init(pair: ConvertViewModel, service: CurrencyServiceProtocol) {
        self.pair = pair
        self.service = service
    }

    /// Flips which currency is handed over, for this tab only. The
    /// conversion screen's pair keeps its direction.
    func swapRoles() {
        receiveSlot = effectiveReceiveSlot == .from ? .to : .from
    }

    func setReceiveCurrency(_ code: String) {
        set(code, slot: effectiveReceiveSlot)
    }

    func setGiveCurrency(_ code: String) {
        set(code, slot: effectiveReceiveSlot == .from ? .to : .from)
    }

    private func set(_ code: String, slot: Slot) {
        // Pin the roles first: the automatic choice could flip once the
        // GPS currency leaves the pair.
        receiveSlot = effectiveReceiveSlot
        let other = slot == .from ? pair.toCurrency : pair.fromCurrency
        if code == other {
            // Picking the other side's currency swaps the pair rather than
            // making both sides the same.
            pair.batchUpdate(from: pair.toCurrency, to: pair.fromCurrency)
            return
        }
        switch slot {
        case .from: pair.batchUpdate(from: code)
        case .to: pair.batchUpdate(to: code)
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
    /// Pairs with a fetch in flight.
    private var loadingKeys: Set<String> = []

    private var pairKey: String { "\(giveCurrency)>\(receiveCurrency)" }

    var isLoadingMidRate: Bool { loadingKeys.contains(pairKey) }

    /// Receive per one give, only if it was fetched for the current pair.
    var midRate: Double? { midRates[pairKey]?.rate }

    var lastUpdated: Date? { midRates[pairKey]?.updated }

    func refreshMidRate() async {
        let give = giveCurrency
        let receive = receiveCurrency
        let key = pairKey
        guard !isSpecialPair else { return }
        loadingKeys.insert(key)
        defer { loadingKeys.remove(key) }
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
