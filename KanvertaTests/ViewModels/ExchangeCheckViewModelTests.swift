import XCTest
@testable import Kanverta

/// 両替チェック画面の状態。通貨の役割、入力の読み取り、市場レートの取得。
@MainActor
final class ExchangeCheckViewModelTests: XCTestCase {

    private func makePair(from: String, to: String, service: MockCurrencyService) -> ConvertViewModel {
        ConvertViewModel(
            service: service,
            stateStore: InMemoryConversionStateStore(lastCurrencyPair: CurrencyPair(from: from, to: to))
        )
    }

    // MARK: - 渡す側・受け取る側

    func testReceiveIsGPSCurrencyWhenInPair() {
        let service = MockCurrencyService()
        let pair = makePair(from: "JPY", to: "THB", service: service)
        pair.evaluateGPSDetection(countryCode: "TH", currencyCode: "THB")
        let vm = ExchangeCheckViewModel(pair: pair, service: service)
        XCTAssertEqual(vm.receiveCurrency, "THB")
        XCTAssertEqual(vm.giveCurrency, "JPY")
    }

    /// 換算画面は「現地→自国」で使われることが多い。上の通貨を受け取る側にする。
    func testReceiveDefaultsToFromCurrency() {
        let service = MockCurrencyService()
        let vm = ExchangeCheckViewModel(pair: makePair(from: "THB", to: "JPY", service: service), service: service)
        XCTAssertEqual(vm.receiveCurrency, "THB")
        XCTAssertEqual(vm.giveCurrency, "JPY")
    }

    func testSwapRolesDoesNotChangeConvertPair() {
        let service = MockCurrencyService()
        let pair = makePair(from: "THB", to: "JPY", service: service)
        let vm = ExchangeCheckViewModel(pair: pair, service: service)
        vm.swapRoles()
        XCTAssertEqual(vm.receiveCurrency, "JPY")
        XCTAssertEqual(vm.giveCurrency, "THB")
        XCTAssertEqual(pair.fromCurrency, "THB")
        XCTAssertEqual(pair.toCurrency, "JPY")
    }

    /// 通貨を選び直すと、その役割の通貨が換算画面のペアにも入る。
    func testSettingReceiveCurrencyWritesBackToPair() {
        let service = MockCurrencyService()
        let pair = makePair(from: "THB", to: "JPY", service: service)
        let vm = ExchangeCheckViewModel(pair: pair, service: service)
        vm.setReceiveCurrency("KRW")
        XCTAssertEqual(pair.fromCurrency, "KRW")
        XCTAssertEqual(vm.receiveCurrency, "KRW")
        vm.setGiveCurrency("USD")
        XCTAssertEqual(pair.toCurrency, "USD")
    }

    // MARK: - 数字の読み取り

    func testParsesCommaDecimal() {
        XCTAssertEqual(ExchangeCheckViewModel.parseNumber("0,2185"), 0.2185)
        XCTAssertEqual(ExchangeCheckViewModel.parseNumber("0.2185"), 0.2185)
        XCTAssertEqual(ExchangeCheckViewModel.parseNumber("1,234.5"), 1234.5)
        XCTAssertEqual(ExchangeCheckViewModel.parseNumber("1.234,5"), 1234.5)
        XCTAssertEqual(ExchangeCheckViewModel.parseNumber(" 32.10 "), 32.10)
    }

    func testParsesGarbageAsNil() {
        for text in ["", ".", ",", "abc", "1e999", "0", "-5"] {
            XCTAssertNil(ExchangeCheckViewModel.parseNumber(text), text)
        }
    }

    // MARK: - 判定が出ない場合

    func testEmptyBoardIsEmptyState() async {
        let service = MockCurrencyService(ratesByBase: ["JPY": ["THB": 0.2225]])
        let vm = ExchangeCheckViewModel(pair: makePair(from: "THB", to: "JPY", service: service), service: service)
        await vm.refreshMidRate()
        XCTAssertEqual(vm.state, .empty)
    }

    func testNoMarketRateGivesNoVerdict() async {
        let service = MockCurrencyService(errorToThrow: AppError.networkUnavailable)
        let vm = ExchangeCheckViewModel(pair: makePair(from: "THB", to: "JPY", service: service), service: service)
        vm.boardText = "0.22"
        await vm.refreshMidRate()
        XCTAssertEqual(vm.state, .noMarketRate)
    }

    func testSpecialCurrencyGivesNoVerdict() async {
        let service = MockCurrencyService(ratesByBase: ["JPY": ["BTC": 0.0000001]])
        let vm = ExchangeCheckViewModel(pair: makePair(from: "BTC", to: "JPY", service: service), service: service)
        vm.boardText = "0.0000001"
        await vm.refreshMidRate()
        XCTAssertEqual(vm.state, .specialCurrency)
    }

    func testFarOffBoardIsRateMismatch() async {
        let service = MockCurrencyService(ratesByBase: ["JPY": ["THB": 0.2225]])
        let vm = ExchangeCheckViewModel(pair: makePair(from: "THB", to: "JPY", service: service), service: service)
        vm.boardText = "3"
        await vm.refreshMidRate()
        XCTAssertEqual(vm.state, .rateMismatch)
    }

    /// 換算画面でペアを変えたあとは、新しいペアの市場レートを使う（古いレートで判定しない）。
    func testPairChangeRefetchesMidRate() async {
        let service = MockCurrencyService(ratesByBase: ["JPY": ["THB": 0.2225, "KRW": 9.3]])
        let pair = makePair(from: "THB", to: "JPY", service: service)
        let vm = ExchangeCheckViewModel(pair: pair, service: service)
        await vm.refreshMidRate()
        XCTAssertEqual(vm.midRate, 0.2225)

        pair.batchUpdate(from: "KRW", to: "JPY")
        XCTAssertNil(vm.midRate, "前のペアのレートは使わない")
        await vm.refreshMidRate()
        XCTAssertEqual(vm.midRate, 9.3)
    }

    // MARK: - 解釈の切り替え・手数料

    func testCycleInterpretationMovesToNextReading() async {
        let service = MockCurrencyService(ratesByBase: ["USD": ["EUR": 0.92]])
        let vm = ExchangeCheckViewModel(pair: makePair(from: "EUR", to: "USD", service: service), service: service)
        vm.boardText = "0.90"
        await vm.refreshMidRate()
        XCTAssertEqual(reading(vm.state), .direct)
        vm.cycleInterpretation()
        XCTAssertEqual(reading(vm.state), .inverse)
        vm.cycleInterpretation()
        XCTAssertEqual(reading(vm.state), .direct)
    }

    func testFeeUnitMapsToFee() async {
        let service = MockCurrencyService(ratesByBase: ["JPY": ["THB": 0.25]])
        let vm = ExchangeCheckViewModel(pair: makePair(from: "THB", to: "JPY", service: service), service: service)
        vm.boardText = "0.25"
        vm.amountText = "1000"
        vm.feeText = "100"
        vm.feeUnit = .fixedGive
        await vm.refreshMidRate()
        guard case .outcome(.result(let r), _) = vm.state else { return XCTFail("\(vm.state)") }
        XCTAssertEqual(r.received ?? 0, 225, accuracy: 1e-9)   // (1000 - 100) × 0.25
    }

    /// ⇆ を素早く2回押したとき、取り消された取得（THB→JPY）が後から
    /// 書き込まれて、今のペア（JPY→THB）のレートが消えてはいけない。
    func testCancelledRefreshDoesNotClobberCurrentPair() async {
        let gate = Gate()
        let service = MockCurrencyService(
            ratesByBase: ["JPY": ["THB": 0.2225], "THB": ["JPY": 4.49]],
            convertGates: ["THB": gate]
        )
        let vm = ExchangeCheckViewModel(pair: makePair(from: "THB", to: "JPY", service: service), service: service)
        await vm.refreshMidRate()                       // JPY→THB
        XCTAssertEqual(vm.midRate, 0.2225)

        vm.swapRoles()                                  // THB→JPY（取得が止まったまま）
        let stale = Task { await vm.refreshMidRate() }
        await Task.yield()
        vm.swapRoles()                                  // JPY→THB に戻す
        stale.cancel()
        await gate.open()
        await stale.value

        XCTAssertEqual(vm.midRate, 0.2225, "今のペアのレートが残っている")
        XCTAssertFalse(vm.isLoadingMidRate)
    }

    private func reading(_ state: ExchangeCheckViewModel.State) -> ExchangeCheck.Reading? {
        if case .outcome(_, let interpretation) = state { return interpretation.reading }
        return nil
    }
}
