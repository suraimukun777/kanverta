import Foundation

/// The arithmetic behind the exchange check: is a money changer's board rate
/// a good deal compared with the mid-market rate?
///
/// Pure functions only, so every rule the screen shows is pinned by tests.
/// Rates are always "receive per one give" (e.g. THB per 1 JPY).
enum ExchangeCheck {

    // MARK: - Reading the board

    /// How a number on the board can map onto "receive per one give".
    /// Boards are written either way round, and some quote per 100 or 1000
    /// units (KRW per 100 JPY, VND per 1000 JPY).
    enum Reading: CaseIterable, Equatable {
        case direct, inverse, per100, inversePer100, per1000, inversePer1000

        func rate(for x: Double) -> Double {
            switch self {
            case .direct: x
            case .inverse: 1 / x
            case .per100: x / 100
            case .inversePer100: 100 / x
            case .per1000: x / 1000
            case .inversePer1000: 1000 / x
            }
        }
    }

    struct Interpretation: Equatable {
        let reading: Reading
        /// Receive per one give.
        let rate: Double
    }

    /// How far a reading may sit from the market and still count as one.
    /// Airport and tourist booths reach about 15%; 30% leaves room for the
    /// worst of them without letting a ×100 misreading through.
    static let readingTolerance = 1.3

    /// The plausible readings of `x`, best first. Empty when no reading is
    /// within `readingTolerance` of `m` — the number is then probably
    /// mistyped or for another pair, and no verdict should be shown.
    ///
    /// Readings a money changer could actually offer come before ones better
    /// than the market (which would only say "enter the other number"); within
    /// each group, the one closest to the market comes first. Near 1:1 pairs
    /// both directions fit, and the closer one is often the "too good" one.
    static func interpretations(boardNumber x: Double, midRate m: Double) -> [Interpretation] {
        guard x.isFinite, x > 0, m.isFinite, m > 0 else { return [] }
        func isTooGood(_ i: Interpretation) -> Bool { (m - i.rate) / m * 100 < tooGoodThreshold }
        return Reading.allCases
            .map { Interpretation(reading: $0, rate: $0.rate(for: x)) }
            .filter { $0.rate.isFinite && $0.rate >= m / readingTolerance && $0.rate <= m * readingTolerance }
            .sorted {
                let (a, b) = (isTooGood($0), isTooGood($1))
                if a != b { return !a }
                return abs(log($0.rate / m)) < abs(log($1.rate / m))
            }
    }

    /// Example numbers for the "how to read the board" picture: the money
    /// changer's buying rate (what the user gets, 3% under the market) and its
    /// selling rate (3% over), both as receive per one give.
    static func sampleBoard(midRate m: Double) -> (buy: Double, sell: Double) {
        (m * 0.97, m * 1.03)
    }

    // MARK: - Verdict

    enum Verdict: Equatable { case good, fair, expensive }

    /// Same bands for every currency: banks run about 2–4%, airports and
    /// tourist booths 8–15%.
    /// The markup as the screen shows it: one decimal place. The verdict is
    /// taken from this value, so "Good · 3%" can never appear when the bands
    /// say Good means under 3%.
    static func shownMarkup(_ markupPercent: Double) -> Double {
        let rounded = (markupPercent * 10).rounded() / 10
        return rounded == 0 ? 0 : rounded   // no "-0%"
    }

    static func verdict(markupPercent: Double) -> Verdict {
        let shown = shownMarkup(markupPercent)
        if shown < 3 { return .good }
        if shown < 7 { return .fair }
        return .expensive
    }

    // MARK: - Evaluation

    enum Fee: Equatable {
        case none
        case percent(Double)
        case fixedInReceive(Double)
        case fixedInGive(Double)
    }

    struct Result: Equatable {
        let verdict: Verdict
        /// Total cost against the market rate, fee included.
        let markupPercent: Double
        /// The amount-dependent figures are nil until an amount is entered.
        let received: Double?
        let marketReceived: Double?
        let lossInReceive: Double?
        let lossInGive: Double?
    }

    enum Outcome: Equatable {
        case result(Result)
        /// A fixed fee's weight depends on the amount.
        case needsAmount
        /// Better than the market by more than `tooGoodThreshold`: almost
        /// certainly the board's other number (the one in the customer's favour).
        case tooGood
        case feeExceedsAmount
    }

    /// Mid-market rates move and sources differ a little, so a board slightly
    /// better than our mid rate is believable; more than this is not.
    static let tooGoodThreshold = -0.5

    static func evaluate(boardRate b: Double, midRate m: Double, amount: Double?, fee: Fee) -> Outcome {
        // An amount too large to multiply (hundreds of digits) is treated as
        // not entered, so nothing downstream turns into ∞ or NaN.
        let a = amount.flatMap { $0.isFinite && $0 > 0 && ($0 * max(b, m)).isFinite ? $0 : nil }

        let received: Double?
        let markup: Double
        switch fee {
        case .none:
            received = a.map { $0 * b }
            markup = (m - b) / m * 100
        case .percent(let p):
            let effective = b * (1 - p / 100)
            received = a.map { $0 * effective }
            markup = (m - effective) / m * 100
        case .fixedInReceive(let f):
            guard let a else { return .needsAmount }
            let r = a * b - f
            received = r
            markup = (a * m - r) / (a * m) * 100
        case .fixedInGive(let f):
            guard let a else { return .needsAmount }
            let r = (a - f) * b
            received = r
            markup = (a * m - r) / (a * m) * 100
        }

        if let received, received <= 0 { return .feeExceedsAmount }
        if case .percent(let p) = fee, p >= 100 { return .feeExceedsAmount }
        if markup < tooGoodThreshold { return .tooGood }

        let market = a.map { $0 * m }
        let loss = market.flatMap { market in received.map { market - $0 } }
        return .result(Result(
            verdict: verdict(markupPercent: markup),
            markupPercent: markup,
            received: received,
            marketReceived: market,
            lossInReceive: loss,
            lossInGive: loss.map { $0 / m }
        ))
    }
}
