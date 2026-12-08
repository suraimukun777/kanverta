import XCTest
@testable import Kanverta

/// 両替チェックの計算部品。看板の数字の解釈、手数料込みの上乗せ率、判定。
final class ExchangeCheckTests: XCTestCase {

    // MARK: - 看板の数字の解釈

    /// 1 USD = 32.10 THB と書かれた看板。
    func testDirectReadingWins() {
        XCTAssertEqual(ExchangeCheck.interpretations(boardNumber: 32.10, midRate: 32.5).first?.reading, .direct)
    }

    /// 円→バーツで、看板が「1 THB = 4.60 JPY」の向き。
    func testInverseReading() {
        let first = ExchangeCheck.interpretations(boardNumber: 4.60, midRate: 0.2225).first
        XCTAssertEqual(first?.reading, .inverse)
        XCTAssertEqual(first?.rate ?? 0, 1 / 4.60, accuracy: 1e-9)
    }

    /// 韓国でよくある「100円 = 905ウォン」。
    func testPer100Reading() {
        XCTAssertEqual(ExchangeCheck.interpretations(boardNumber: 905, midRate: 9.3).first?.reading, .per100)
    }

    /// ベトナムの「1000円 = 160,000ドン」。
    func testPer1000Reading() {
        XCTAssertEqual(ExchangeCheck.interpretations(boardNumber: 160_000, midRate: 165).first?.reading, .per1000)
    }

    /// どう読んでも市場から ±30% を超えるなら、解釈なし。
    func testNoReadingFarFromMarket() {
        XCTAssertTrue(ExchangeCheck.interpretations(boardNumber: 50, midRate: 32.5).isEmpty)
    }

    /// USD/EUR のように 1 に近いと、向きが2通りありうる。近い順に並ぶ。
    func testAmbiguousNearOneListsBothSortedByCloseness() {
        let readings = ExchangeCheck.interpretations(boardNumber: 0.90, midRate: 0.92).map(\.reading)
        XCTAssertEqual(Array(readings.prefix(2)), [.direct, .inverse])
    }

    /// 市場 1.02 で看板 0.97。逆向き（1.031）のほうが市場に近いが、それだと
    /// 「良すぎる」になる。まっとうな読み方（手数料 4.9%）を先にする。
    func testPrefersReadingThatIsNotTooGood() {
        let readings = ExchangeCheck.interpretations(boardNumber: 0.97, midRate: 1.02).map(\.reading)
        XCTAssertEqual(readings.first, .direct)
        XCTAssertTrue(readings.contains(.inverse), "逆向きも切り替えで選べる")
    }

    // MARK: - 看板の見方の絵

    /// 絵に出す例の数字。受け取りが少ない方（買い）は市場の 3% 下、もう一方は 3% 上。
    /// 「買い」をそのまま入れると判定が出る（＝絵のとおりに入れれば使える）。
    func testSampleBoardAroundMarket() throws {
        let board = ExchangeCheck.sampleBoard(midRate: 0.2225)
        XCTAssertEqual(board.buy, 0.2225 * 0.97, accuracy: 1e-12)
        XCTAssertEqual(board.sell, 0.2225 * 1.03, accuracy: 1e-12)
        let reading = try XCTUnwrap(ExchangeCheck.interpretations(boardNumber: board.buy, midRate: 0.2225).first)
        XCTAssertEqual(reading.reading, .direct)
        XCTAssertEqual(ExchangeCheck.verdict(markupPercent: 3.0), .fair)
    }

    // MARK: - 判定

    func testVerdictBoundaries() {
        XCTAssertEqual(ExchangeCheck.verdict(markupPercent: 2.94), .good)
        XCTAssertEqual(ExchangeCheck.verdict(markupPercent: 3.00), .fair)
        XCTAssertEqual(ExchangeCheck.verdict(markupPercent: 6.94), .fair)
        XCTAssertEqual(ExchangeCheck.verdict(markupPercent: 7.00), .expensive)
    }

    /// 画面には小数1桁で出す。2.96% は「3%」と出るので、判定も「普通」にそろえる
    /// （「良い・手数料 3%」と出ると、3% 未満が良いという説明と食い違う）。
    func testVerdictMatchesShownRounding() {
        XCTAssertEqual(ExchangeCheck.shownMarkup(2.96), 3.0)
        XCTAssertEqual(ExchangeCheck.verdict(markupPercent: 2.96), .fair)
        XCTAssertEqual(ExchangeCheck.verdict(markupPercent: 6.96), .expensive)
        XCTAssertEqual(ExchangeCheck.shownMarkup(-0.04), 0.0)
        XCTAssertEqual(ExchangeCheck.shownMarkup(12.345), 12.3)
    }

    // MARK: - 受け取り額・手数料

    /// 300 USD、看板 31.5、市場 32.5 → 受け取り 9,450、市場なら 9,750、損 300 THB。
    func testNoFeeWithAmount() throws {
        let r = try result(ExchangeCheck.evaluate(boardRate: 31.5, midRate: 32.5, amount: 300, fee: .none))
        XCTAssertEqual(try XCTUnwrap(r.received), 9450, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(r.marketReceived), 9750, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(r.lossInReceive), 300, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(r.lossInGive), 300 / 32.5, accuracy: 1e-6)
        XCTAssertEqual(r.verdict, .fair)
    }

    /// % の手数料は金額によらないので、金額が空でも判定が出る。
    func testPercentFeeWithoutAmountStillJudges() throws {
        let r = try result(ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: nil, fee: .percent(2)))
        XCTAssertEqual(r.markupPercent, 2, accuracy: 1e-9)
        XCTAssertNil(r.received)
        XCTAssertEqual(r.verdict, .good)
    }

    /// 固定額の手数料は金額で効き方が変わるので、金額が入るまで判定しない。
    func testFixedFeeNeedsAmount() {
        XCTAssertEqual(ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: nil, fee: .fixedInReceive(100)),
                       .needsAmount)
    }

    func testFixedFeeInReceive() throws {
        let r = try result(ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: 100, fee: .fixedInReceive(100)))
        XCTAssertEqual(try XCTUnwrap(r.received), 3150, accuracy: 1e-6)
    }

    func testFixedFeeInGive() throws {
        let r = try result(ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: 100, fee: .fixedInGive(2)))
        XCTAssertEqual(try XCTUnwrap(r.received), 3185, accuracy: 1e-6)
    }

    func testFeeExceedingAmount() {
        XCTAssertEqual(ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: 1, fee: .fixedInReceive(50)),
                       .feeExceedsAmount)
    }

    /// 市場より 1% も良いのは、看板のもう一方（客に有利な方）を入れたとき。
    func testTooGoodMeansOtherSideOfBoard() {
        XCTAssertEqual(ExchangeCheck.evaluate(boardRate: 32.825, midRate: 32.5, amount: nil, fee: .none), .tooGood)
    }

    /// 市場よりわずかに良い（-0.3%）のはありうる。良いと判定する。
    func testSlightlyBetterThanMarketIsStillGood() throws {
        let r = try result(ExchangeCheck.evaluate(boardRate: 32.5975, midRate: 32.5, amount: nil, fee: .none))
        XCTAssertEqual(r.verdict, .good)
    }

    func testRejectsNonPositiveAndNonFinite() {
        XCTAssertTrue(ExchangeCheck.interpretations(boardNumber: 0, midRate: 32.5).isEmpty)
        XCTAssertTrue(ExchangeCheck.interpretations(boardNumber: .infinity, midRate: 32.5).isEmpty)
        XCTAssertTrue(ExchangeCheck.interpretations(boardNumber: 32.5, midRate: 0).isEmpty)
        XCTAssertEqual(ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: 0, fee: .none),
                       ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: nil, fee: .none),
                       "金額 0 は未入力と同じ扱い")
    }

    /// 300桁を超える金額は Double では有限でも、掛け算で ∞ になる。NaN% を出さない。
    func testHugeAmountNeverShowsNaN() {
        for fee in [ExchangeCheck.Fee.none, .percent(2), .fixedInReceive(100), .fixedInGive(2)] {
            let outcome = ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: 1e308, fee: fee)
            if case .result(let r) = outcome {
                XCTAssertTrue(r.markupPercent.isFinite, "\(fee)")
                for v in [r.received, r.marketReceived, r.lossInReceive, r.lossInGive] {
                    if let v { XCTAssertTrue(v.isFinite, "\(fee)") }
                }
            }
        }
    }

    // MARK: - Helpers

    private func result(_ outcome: ExchangeCheck.Outcome, file: StaticString = #filePath, line: UInt = #line) throws -> ExchangeCheck.Result {
        guard case .result(let r) = outcome else {
            XCTFail("判定が出なかった: \(outcome)", file: file, line: line)
            throw XCTSkip()
        }
        return r
    }
}
