import XCTest
import SwiftData
@testable import Kanverta

@MainActor
final class ConvertViewModelTests: XCTestCase {

    private var container: ModelContainer!
    private var vm: ConvertViewModel!

    override func setUp() async throws {
        try await super.setUp()

        let schema = Schema([
            ConversionHistory.self,
            CachedExchangeRate.self,
            UserPreferences.self,
            RateAlert.self,
            FavoriteConversion.self,
            UsageFrequency.self,
        ])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, configurations: [config])
        vm = ConvertViewModel(
            modelContainer: container,
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
            )
        )
    }

    override func tearDown() async throws {
        vm = nil
        container = nil
        try await super.tearDown()
    }

    // MARK: - formattedInput

    func testFormattedInputEmptyReturnsZero() {
        vm.inputAmount = ""
        XCTAssertEqual(vm.formattedInput, "0")
    }

    func testFormattedInputThousandGrouping() {
        vm.inputAmount = "1000"
        XCTAssertEqual(vm.formattedInput, "1,000")
    }

    func testFormattedInputLargeNumber() {
        vm.inputAmount = "1000000"
        XCTAssertEqual(vm.formattedInput, "1,000,000")
    }

    func testFormattedInputWithDecimal() {
        vm.inputAmount = "123.45"
        XCTAssertEqual(vm.formattedInput, "123.45")
    }

    func testFormattedInputWithDecimalAndGrouping() {
        vm.inputAmount = "12345.67"
        XCTAssertEqual(vm.formattedInput, "12,345.67")
    }

    func testFormattedInputDecimalPointOnly() {
        vm.inputAmount = "100."
        XCTAssertEqual(vm.formattedInput, "100.")
    }

    func testFormattedInputSmallNumber() {
        vm.inputAmount = "5"
        XCTAssertEqual(vm.formattedInput, "5")
    }

    func testFormattedInputInvalidIsRejected() {
        vm.inputAmount = "abc"
        // Input validation rejects non-numeric, reverts to "" → formattedInput returns "0"
        XCTAssertEqual(vm.formattedInput, "0")
    }

    // MARK: - Same-currency conversion

    func testSameCurrencyConversion() async {
        vm.fromCurrency = "USD"
        vm.toCurrency = "USD"
        vm.inputAmount = "100"

        await vm.convert()

        XCTAssertEqual(vm.convertedAmount, 100.0)
        XCTAssertEqual(vm.rate, 1.0)
        XCTAssertFalse(vm.isLoading)
    }

    func testSameCurrencyConversionDifferentAmount() async {
        vm.fromCurrency = "JPY"
        vm.toCurrency = "JPY"
        vm.inputAmount = "5000"

        await vm.convert()

        XCTAssertEqual(vm.convertedAmount, 5000.0)
        XCTAssertEqual(vm.rate, 1.0)
    }

    // MARK: - Empty / invalid input conversion
    //
    // Under the new contract (A1/I1), an early-return from `convert()` no
    // longer wipes `rate` to nil — it still shows the current pair's rate,
    // only `convertedAmount` is cleared. These three tests construct their
    // own `ConvertViewModel` with `MockCurrencyService` (never the shared
    // `vm`, which resolves a real `CurrencyService`) so they exercise the
    // new behavior without any network access.

    func testConvertWithEmptyInput() async {
        let sut = ConvertViewModel(
            service: MockCurrencyService(rates: ["JPY": 150.0]),
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
            )
        )
        sut.inputAmount = ""
        await sut.convert()

        XCTAssertNil(sut.convertedAmount)
        XCTAssertEqual(sut.rate, 150.0, "空入力でも現在のペアのレートは消えず表示され続ける")
        XCTAssertFalse(sut.isLoading)
    }

    func testConvertWithZeroAmount() async {
        let sut = ConvertViewModel(
            service: MockCurrencyService(rates: ["JPY": 150.0]),
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
            )
        )
        sut.inputAmount = "0"
        await sut.convert()

        XCTAssertNil(sut.convertedAmount)
        XCTAssertEqual(sut.rate, 150.0, "0円でも現在のペアのレートは消えず表示され続ける")
    }

    func testConvertWithNegativeAmount() async {
        let sut = ConvertViewModel(
            service: MockCurrencyService(rates: ["JPY": 150.0]),
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
            )
        )
        sut.inputAmount = "-10"
        await sut.convert()

        XCTAssertNil(sut.convertedAmount)
        XCTAssertEqual(sut.rate, 150.0, "不正な入力でも現在のペアのレートは消えず表示され続ける")
    }

    // MARK: - A1 (I1): Changing currency with no amount keeps the rate visible

    func testChangingCurrencyWithEmptyInputKeepsRateVisible() async throws {
        let sut = ConvertViewModel(
            service: MockCurrencyService(rates: ["EUR": 0.9, "GBP": 0.8]),
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "USD", to: "EUR")
            )
        )
        await sut.fetchInitialRate()
        XCTAssertEqual(sut.rate, 0.9)

        sut.toCurrency = "GBP"
        try await Task.sleep(for: .milliseconds(AppConstants.Timing.conversionDebounceMilliseconds * 2))

        XCTAssertEqual(sut.rate, 0.8, "通貨を変えたらレート行は消えず新しいペアのレートになる")
        XCTAssertNil(sut.convertedAmount)
    }

    /// The reported symptom: the GPS banner's "切り替える" (accept) button
    /// leads straight into this path — accepting a suggestion with no
    /// amount typed must not blank the rate line.
    func testAcceptingGPSSuggestionWithEmptyInputKeepsRateVisible() async throws {
        let sut = ConvertViewModel(
            service: MockCurrencyService(rates: ["JPY": 150.0, "EUR": 0.9]),
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
            )
        )
        await sut.fetchInitialRate()
        XCTAssertEqual(sut.rate, 150.0)

        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")
        sut.acceptSuggestion()
        XCTAssertEqual(sut.toCurrency, "EUR")

        try await Task.sleep(for: .milliseconds(AppConstants.Timing.conversionDebounceMilliseconds * 2))

        XCTAssertEqual(sut.rate, 0.9, "GPS提案を受け入れたら新しいペアのレートが表示されるべき")
        XCTAssertNil(sut.convertedAmount)
    }

    // MARK: - C1: refreshRate() must never leave a stale pair's rate on
    // screen under a new pair's label. Second-pass review found that A1/I1's
    // fix only assigned `rate` on success — every failure path (thrown
    // error, missing key for the new pair, a race with a pair change)
    // left the *previous* pair's rate in place while `rateDescription`
    // rebuilds its label from the *current* from/to. Concretely: USD→JPY
    // shows "1 USD = 150.00 JPY", switch to XAU with no amount typed, and
    // the screen reads "1 USD = 150.00 XAU" with no error, no spinner —
    // gold is nowhere near 150 XAU per USD. None of this needed a network
    // failure; `fetchLatestRates` simply doesn't serve XAU (it's fiat-only;
    // `CurrencyService.convert` is what routes specialCodes to CoinGecko),
    // so the missing key alone reproduces it deterministically.

    func testChangingToXAUWithEmptyInputClearsRateInsteadOfShowingStalePair() async throws {
        // No "XAU" entry — mirrors fetchLatestRates's fiat-only response,
        // which is exactly what refreshRate() used to call directly.
        let mock = MockCurrencyService(rates: ["JPY": 150.0])
        let sut = ConvertViewModel(
            service: mock,
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
            )
        )

        await sut.fetchInitialRate()
        XCTAssertEqual(sut.rate, 150.0)

        sut.toCurrency = "XAU"
        try await Task.sleep(for: .milliseconds(AppConstants.Timing.conversionDebounceMilliseconds * 2))

        XCTAssertNil(sut.rate, "レートが取得できていないペアで、前のペアのレートを「1 USD = 150.00 XAU」のように誤表示してはいけない")
        XCTAssertNil(sut.rateDescription, "取得できていない値からラベルを組み立ててはいけない")
    }

    func testThrowingServiceClearsStaleRateInsteadOfLeavingItVisible() async throws {
        // USD succeeds once (so `rate` has a stale value to leak), then the
        // pair the user switches to fails outright — the silent-failure
        // sibling of the XAU case above (both rate APIs down, or any other
        // throw). The old `catch { logger.error(...) }` only logged; it
        // never cleared `rate`, so this is completely silent to the user,
        // unlike `convert()`'s catch which at least sets `errorMessage`.
        let mock = MockCurrencyService(
            ratesByBase: ["USD": ["JPY": 150.0]],
            throwingBases: ["EUR"]
        )
        let sut = ConvertViewModel(
            service: mock,
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
            )
        )

        await sut.fetchInitialRate()
        XCTAssertEqual(sut.rate, 150.0)

        sut.fromCurrency = "EUR"
        try await Task.sleep(for: .milliseconds(AppConstants.Timing.conversionDebounceMilliseconds * 2))

        XCTAssertNil(sut.rate, "取得が失敗したら前のペアのレートを残してはいけない")
        XCTAssertNil(sut.rateDescription)
    }

    // MARK: - I-A: refreshRate() reads the pair across an await, same
    // defect A2/I2 fixed in convert(). `Task.isCancelled` doesn't protect
    // this entry point — nothing in the repo cancels the `.task` that runs
    // `fetchInitialRate()` — so capturing the pair at entry and comparing
    // it to the live properties on return is what actually has to do the
    // work.

    func testPairChangeDuringInFlightRefreshRateDoesNotAssignStaleResult() async throws {
        // Genuinely different rates per base — a mock that ignores `base`
        // (the pre-fix `MockCurrencyService`) couldn't tell "fetched for
        // the old base" apart from "fetched for the new one".
        let mock = MockCurrencyService(
            ratesByBase: ["EUR": ["GBP": 0.85], "USD": ["GBP": 0.75]],
            convertDelayNanoseconds: 100_000_000,
            fetchLatestRatesDelayNanoseconds: 100_000_000
        )
        let sut = ConvertViewModel(
            service: mock,
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "EUR", to: "GBP")
            )
        )

        // Call refreshRate() directly (not through scheduleConversion) so
        // this task's lifetime is controlled by us, isolating the "capture
        // the pair, don't trust a live re-read after the await" fix from
        // the separate (and here irrelevant) scheduleConversion/cancel
        // machinery.
        let task = Task { await sut.refreshRate() }
        try await Task.sleep(for: .milliseconds(30))
        sut.fromCurrency = "USD" // pair changes while EUR→GBP is in flight

        await task.value

        XCTAssertNil(sut.rate, "await中にペアが変わったら、捕捉時のペアの結果を新しいペアのラベルで表示してはいけない")
    }

    // MARK: - I-1 (3rd review): an overtaken refreshRate() call must write
    // NOTHING, not even a destructive "clear everything" — the pair-mismatch
    // branch and the catch block used to unconditionally null out `rate` /
    // `isOffline` / `lastUpdated` (and the `defer` unconditionally flipped
    // `isLoading`), so a call that lost the race still reached in and wiped
    // whatever a newer, still-relevant call had just written. Concretely:
    // `fetchInitialRate()`'s `.task` is never cancelled by anything in the
    // repo, so a slow launch fetch for the restored pair can return *after*
    // the user has already switched pairs and gotten a correct, fast
    // (cache-hit) rate for the new one — and silently erase it.
    //
    // `Gate` (see CurrencyServiceMocks.swift) makes the ordering structural
    // instead of sleep-based (M-2's critique of the sibling test above):
    // call A is provably still suspended inside `service.convert` — not
    // "probably still running after N ms" — when call B is started and
    // completed.

    func testOvertakenSuccessfulRefreshRateDoesNotClearNewerPairsRate() async throws {
        let gateA = Gate()
        let mock = MockCurrencyService(
            ratesByBase: ["BTC": ["JPY": 6_500_000.0], "USD": ["EUR": 0.9]],
            convertGates: ["BTC": gateA]
        )
        let sut = ConvertViewModel(
            service: mock,
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "BTC", to: "JPY")
            )
        )

        // Call A: refreshRate() for BTC→JPY (the restored launch pair),
        // parked inside service.convert on gateA.
        let taskA = Task { await sut.refreshRate() }
        // Wait until call A has actually entered service.convert (recorded
        // by convertCallCount) and is suspended on the gate, rather than
        // guessing how long that takes.
        while mock.convertCallCount < 1 { await Task.yield() }

        // The user switches to USD→EUR while A is still in flight. This
        // stands in for convert()'s early-return calling refreshRate() —
        // called directly here (as the sibling I-A test above does) to
        // control this call's lifetime independently of the debounce/cancel
        // machinery, which is not what's under test.
        sut.fromCurrency = "USD"
        sut.toCurrency = "EUR"
        await sut.refreshRate() // call B: resolves immediately, no gate on "USD"

        XCTAssertEqual(sut.rate, 0.9, "前提条件: 後発の正しいレートが表示されていること")

        // Release the overtaken call A. It must change nothing.
        await gateA.open()
        await taskA.value

        XCTAssertEqual(sut.rate, 0.9, "追い越された呼び出しが、後発の正しいレートを消してはいけない")
        XCTAssertEqual(
            sut.rateDescription,
            "1 USD = \(NumberFormattingHelper.formatRate(0.9)) EUR",
            "追い越された呼び出しが戻ってきても表示中のペアのラベルは壊れてはいけない"
        )
        XCTAssertFalse(sut.isLoading, "追い越された呼び出しの defer が、後発の呼び出しが下ろしたスピナーを再度上げてはいけない")
    }

    func testOvertakenThrowingRefreshRateDoesNotClearNewerPairsRate() async throws {
        let gateA = Gate()
        let mock = MockCurrencyService(
            ratesByBase: ["USD": ["EUR": 0.9]],
            throwingBases: ["BTC"],
            convertGates: ["BTC": gateA]
        )
        let sut = ConvertViewModel(
            service: mock,
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "BTC", to: "JPY")
            )
        )

        let taskA = Task { await sut.refreshRate() } // will throw once released
        while mock.convertCallCount < 1 { await Task.yield() }

        sut.fromCurrency = "USD"
        sut.toCurrency = "EUR"
        await sut.refreshRate()
        XCTAssertEqual(sut.rate, 0.9, "前提条件: 後発の正しいレートが表示されていること")

        await gateA.open()
        await taskA.value

        XCTAssertEqual(sut.rate, 0.9, "見捨てられた失敗リクエストの catch が、後発の正しいレートを消してはいけない")
        XCTAssertNil(sut.errorMessage, "見捨てられた失敗リクエストのエラーを、現在表示中のペアに出してはいけない")
    }

    // MARK: - I-B: pair restoration made crypto/metal launch pairs reach
    // refreshRate() for the first time. Calling `fetchLatestRates` directly
    // bypasses `CurrencyService.convert`'s `specialCodes` routing to
    // CoinGecko entirely, so a user whose last pair was e.g. BTC→JPY would
    // launch with no rate line until they typed an amount.

    func testCryptoPairResolvesAtLaunchThroughConvertRouting() async {
        let mock = MockCurrencyService(rates: ["JPY": 6_500_000.0])
        let sut = ConvertViewModel(
            service: mock,
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "BTC", to: "JPY")
            )
        )

        await sut.fetchInitialRate()

        XCTAssertEqual(sut.rate, 6_500_000.0, "起動時、暗号通貨ペアでもレートが取得されるべき")
        XCTAssertEqual(
            mock.convertCallCount, 1,
            "specialCodes を含みうるペアは fetchLatestRates ではなく convert(amount:from:to:) を経由すべき"
        )
        XCTAssertEqual(mock.fetchLatestRatesCallCount, 0)
    }

    // MARK: - swapCurrencies

    func testSwapCurrencies() {
        vm.fromCurrency = "USD"
        vm.toCurrency = "JPY"

        vm.swapCurrencies()

        XCTAssertEqual(vm.fromCurrency, "JPY")
        XCTAssertEqual(vm.toCurrency, "USD")
    }

    // MARK: - I-2 (3rd review): swapCurrencies()'s optimistic `1 / prevRate`
    // branch is skipped whenever there's no `convertedAmount` to invert (an
    // empty input at swap time — e.g. the very first swap after launch,
    // before the user has typed anything). With no `else`, `rate` was left
    // holding the pre-swap pair's value, now mislabeled under the swapped
    // from/to. The doc comment above `refreshRate()` calls this optimistic
    // update the invariant's one sanctioned exception; this test is the
    // case where that exception doesn't apply and the fallback must be the
    // same as everywhere else — clear it rather than mislabel it.
    func testSwapWithEmptyInputClearsRateInsteadOfShowingStalePairUnderSwappedLabels() async throws {
        let sut = ConvertViewModel(
            service: MockCurrencyService(rates: ["JPY": 150.0]),
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
            )
        )
        await sut.fetchInitialRate()
        XCTAssertEqual(sut.rate, 150.0)
        XCTAssertNil(sut.convertedAmount, "前提条件: 空入力なので変換済み金額は無い")

        sut.swapCurrencies()

        XCTAssertEqual(sut.fromCurrency, "JPY")
        XCTAssertEqual(sut.toCurrency, "USD")
        XCTAssertNil(sut.rate, "楽観更新できる値が無いのに、前ペアのレートを swap 後のラベルの下に見せてはいけない")
    }

    // MARK: - formattedResult default

    func testFormattedResultDefaultIsZero() {
        XCTAssertEqual(vm.formattedResult, "0")
    }

    // MARK: - rateDescription

    func testRateDescriptionNilWhenNoRate() {
        XCTAssertNil(vm.rateDescription)
    }

    // MARK: - Initial state

    func testInitialState() {
        XCTAssertEqual(vm.fromCurrency, "USD")
        XCTAssertEqual(vm.toCurrency, "JPY")
        XCTAssertEqual(vm.inputAmount, "")
        XCTAssertNil(vm.convertedAmount)
        XCTAssertNil(vm.rate)
        XCTAssertFalse(vm.isLoading)
        XCTAssertNil(vm.errorMessage)
        XCTAssertFalse(vm.isOffline)
        XCTAssertNil(vm.lastUpdated)
    }

    // MARK: - batchUpdate

    func testBatchUpdateSetsAllProperties() {
        vm.batchUpdate(from: "EUR", to: "GBP", amount: "500")
        XCTAssertEqual(vm.fromCurrency, "EUR")
        XCTAssertEqual(vm.toCurrency, "GBP")
        XCTAssertEqual(vm.inputAmount, "500")
    }

    func testBatchUpdatePartialFrom() {
        vm.batchUpdate(from: "EUR")
        XCTAssertEqual(vm.fromCurrency, "EUR")
        XCTAssertEqual(vm.toCurrency, "JPY") // unchanged
        XCTAssertEqual(vm.inputAmount, "") // unchanged
    }

    func testBatchUpdatePartialTo() {
        vm.batchUpdate(to: "GBP")
        XCTAssertEqual(vm.fromCurrency, "USD") // unchanged
        XCTAssertEqual(vm.toCurrency, "GBP")
    }

    func testBatchUpdatePartialAmount() {
        vm.batchUpdate(amount: "999")
        XCTAssertEqual(vm.inputAmount, "999")
    }

    func testBatchUpdateNilParameters() {
        vm.fromCurrency = "EUR"
        vm.toCurrency = "GBP"
        vm.inputAmount = "100"

        vm.batchUpdate() // all nil
        XCTAssertEqual(vm.fromCurrency, "EUR")
        XCTAssertEqual(vm.toCurrency, "GBP")
        XCTAssertEqual(vm.inputAmount, "100")
    }

    // MARK: - Input Validation (via didSet)

    func testInputValidationRejectsLetters() {
        vm.inputAmount = "123"
        vm.inputAmount = "abc"
        // Invalid input should revert to previous value
        XCTAssertEqual(vm.inputAmount, "123")
    }

    func testInputValidationRejectsMultipleDots() {
        vm.inputAmount = "1.2"
        vm.inputAmount = "1.2.3"
        XCTAssertEqual(vm.inputAmount, "1.2")
    }

    func testInputValidationRejectsTooLongInput() {
        vm.inputAmount = "12345"
        let longInput = String(repeating: "1", count: 20)
        vm.inputAmount = longInput
        XCTAssertEqual(vm.inputAmount, "12345")
    }

    func testInputValidationAcceptsValidInput() {
        vm.inputAmount = "123.45"
        XCTAssertEqual(vm.inputAmount, "123.45")
    }

    func testInputValidationAcceptsEmptyString() {
        vm.inputAmount = "123"
        vm.inputAmount = ""
        XCTAssertEqual(vm.inputAmount, "")
    }

    func testInputValidationAcceptsDecimalPoint() {
        vm.inputAmount = "100."
        XCTAssertEqual(vm.inputAmount, "100.")
    }

    func testInputValidationRejectsSpecialCharacters() {
        vm.inputAmount = "50"
        vm.inputAmount = "50$"
        XCTAssertEqual(vm.inputAmount, "50")
    }

    // MARK: - lastUpdatedDescription

    func testLastUpdatedDescriptionNilWhenNoDate() {
        XCTAssertNil(vm.lastUpdatedDescription)
    }

    // MARK: - formattedResult with conversion

    func testFormattedResultAfterSameCurrencyConversion() async {
        vm.fromCurrency = "USD"
        vm.toCurrency = "USD"
        vm.inputAmount = "1234"

        await vm.convert()

        // Should format as USD (2 decimals)
        XCTAssertEqual(vm.formattedResult, "1,234.00")
    }

    func testFormattedResultForZeroDecimalCurrency() async {
        vm.fromCurrency = "JPY"
        vm.toCurrency = "JPY"
        vm.inputAmount = "1500"

        await vm.convert()

        // JPY is zero-decimal
        XCTAssertEqual(vm.formattedResult, "1,500")
    }

    // MARK: - State Restoration

    func testRestoresSavedCurrencyPair() {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "EUR", to: "GBP")
        )
        let restored = ConvertViewModel(modelContainer: container, stateStore: store)

        XCTAssertEqual(restored.fromCurrency, "EUR")
        XCTAssertEqual(restored.toCurrency, "GBP")
    }

    func testFallsBackToRegionWhenStoreIsEmpty() {
        let store = InMemoryConversionStateStore()
        let fresh = ConvertViewModel(modelContainer: container, stateStore: store)

        // Wiring check only: an empty store must reach the region-fallback
        // path and produce *some* resolvable, non-identity pair. The
        // fallback formula itself is verified directly and deterministically
        // in testRegionFallbackForJapanIsUSDToJPY /
        // testRegionFallbackForUnitedStatesIsEURToUSD below, which inject
        // the region instead of depending on the simulator's locale (the
        // old version of this test built its expectation with the exact
        // same formula as the implementation, so it couldn't catch a wrong
        // formula — only that *some* formula ran).
        XCTAssertNotEqual(fresh.fromCurrency, fresh.toCurrency)
        XCTAssertNotNil(CurrencyService.currencyByCode[fresh.fromCurrency])
        XCTAssertNotNil(CurrencyService.currencyByCode[fresh.toCurrency])
    }

    // MARK: - A5 (M2): Region fallback is a pure, directly-testable function

    /// Deviation from the plan: the plan asked for an *instance* method
    /// taking `region` with a default argument of
    /// `Locale.current.region?.identifier ?? "US"`. Implemented instead as
    /// a `static` pure function (`ConvertViewModel.regionFallbackPair`)
    /// with no default — `restoreCurrencyPair()` passes
    /// `Locale.current.region?.identifier ?? "US"` explicitly at the call
    /// site. Same testability goal (region is injectable, no `self`/state
    /// needed), but avoids a method that reads global state unless you
    /// remember to pass an argument.
    func testRegionFallbackForJapanIsUSDToJPY() {
        let pair = ConvertViewModel.regionFallbackPair(region: "JP")
        XCTAssertEqual(pair, CurrencyPair(from: "USD", to: "JPY"))
    }

    func testRegionFallbackForUnitedStatesIsEURToUSD() {
        let pair = ConvertViewModel.regionFallbackPair(region: "US")
        XCTAssertEqual(pair, CurrencyPair(from: "EUR", to: "USD"))
    }

    // MARK: - A3 (M9): Restoring an unresolvable pair falls back to region default

    func testRestoringUnknownCurrencyCodeFallsBackToRegionDefault() {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "USD", to: "XXX")
        )
        let sut = ConvertViewModel(modelContainer: container, stateStore: store)

        let region = Locale.current.region?.identifier ?? "US"
        let expected = ConvertViewModel.regionFallbackPair(region: region)

        XCTAssertEqual(sut.fromCurrency, expected.from)
        XCTAssertEqual(sut.toCurrency, expected.to, "解決できない通貨コードを復元しようとしたら地域由来の既定に戻るべき")
    }

    func testRestoringPairWithUnknownFromCurrencyFallsBackToRegionDefault() {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "XXX", to: "JPY")
        )
        let sut = ConvertViewModel(modelContainer: container, stateStore: store)

        let region = Locale.current.region?.identifier ?? "US"
        let expected = ConvertViewModel.regionFallbackPair(region: region)

        XCTAssertEqual(sut.fromCurrency, expected.from)
        XCTAssertEqual(sut.toCurrency, expected.to)
    }

    func testRestorationDoesNotClearSavedPair() {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "CHF", to: "SEK")
        )
        _ = ConvertViewModel(modelContainer: container, stateStore: store)

        XCTAssertEqual(store.lastCurrencyPair, CurrencyPair(from: "CHF", to: "SEK"))
    }

    // MARK: - Regression: restoration must not schedule a stray conversion

    /// Regression test for the fix in `restoreCurrencyPair()`: assigning
    /// `fromCurrency`/`toCurrency` there fires their `didSet` (it runs from
    /// `init`, which is Phase 2 of two-phase init, where observers *do* fire),
    /// which used to schedule a debounced `convert()`. On launch that stray
    /// task ran ~300ms later with `inputAmount == ""`, hit the early-return
    /// guard in `convert()`, and wiped the `rate` that `fetchInitialRate()`
    /// had just fetched — silently blanking `rateDescription` in the UI.
    ///
    /// Since A1 (I1), an early-return from `convert()` no longer wipes
    /// `rate` — it re-fetches it instead. That means a stray restoration
    /// task would now silently pass this test by re-fetching the same rate,
    /// even if the `isBatchUpdate` suppression that's actually under test
    /// regressed. The call-count assertions below close that hole: they
    /// fail if a second (stray) fetch happens.
    ///
    /// C1 changed which call-count catches that: `refreshRate()` used to
    /// call `service.fetchLatestRates(base:)` directly, so this asserted
    /// `fetchLatestRatesCallCount == 1`. The C1 fix routes it through
    /// `service.convert(amount: 1, ...)` instead (so that specialCodes
    /// pairs resolve — see I-B), which made that assertion fail here even
    /// though nothing about restoration regressed: `fetchLatestRates` is
    /// simply never called on this path anymore. Updated to
    /// `convertCallCount == 1`, the same "no stray second call" intent
    /// pointed at the counter that now actually moves, plus
    /// `fetchLatestRatesCallCount == 0` so this stays strictly as
    /// discriminating as before (it still fails if either path is ever
    /// invoked more than expected).
    func testRestorationDoesNotWipeInitialRate() async throws {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "EUR", to: "GBP")
        )
        let mock = MockCurrencyService(rates: ["GBP": 0.85])
        let sut = ConvertViewModel(
            service: mock,
            stateStore: store
        )

        await sut.fetchInitialRate()
        XCTAssertEqual(sut.rate, 0.85)

        // Wait past the conversion debounce so any task scheduled during
        // restoration would have run by now.
        let debounceMs = AppConstants.Timing.conversionDebounceMilliseconds
        try await Task.sleep(for: .milliseconds(debounceMs * 2))

        XCTAssertEqual(sut.rate, 0.85, "復元時に予約された変換タスクが取得済みレートを消してはいけない")
        XCTAssertEqual(mock.convertCallCount, 1, "復元時に予約された変換タスクが余分な変換を起こしてはいけない")
        XCTAssertEqual(mock.fetchLatestRatesCallCount, 0, "このパスでは fetchLatestRates を呼んではいけない（C1: specialCodes 対応のため convert 経由に変更）")
    }

    // MARK: - State Persistence

    func testPickerChangePersistsPair() {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
        )
        let sut = ConvertViewModel(modelContainer: container, stateStore: store)

        sut.toCurrency = "EUR"

        XCTAssertEqual(store.lastCurrencyPair, CurrencyPair(from: "USD", to: "EUR"))
    }

    func testBatchUpdatePersistsPair() {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
        )
        let sut = ConvertViewModel(modelContainer: container, stateStore: store)

        sut.batchUpdate(from: "GBP", to: "CHF", amount: "10")

        XCTAssertEqual(store.lastCurrencyPair, CurrencyPair(from: "GBP", to: "CHF"))
    }

    func testSwapPersistsReversedPair() {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
        )
        let sut = ConvertViewModel(modelContainer: container, stateStore: store)

        sut.swapCurrencies()

        XCTAssertEqual(store.lastCurrencyPair, CurrencyPair(from: "JPY", to: "USD"))
    }

    func testSwapPersistsExactlyOnce() {
        // The ordering property: persisting at the end of the batch produces
        // one write. Persisting inside both didSet observers would produce two,
        // the first of which is the intermediate state.
        let store = RecordingConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
        )
        let sut = ConvertViewModel(modelContainer: container, stateStore: store)

        sut.swapCurrencies()

        XCTAssertEqual(store.writtenPairs.count, 1, "書き込みは1回であるべき: \(store.writtenPairs)")
        XCTAssertFalse(
            store.writtenPairs.contains { $0.from == $0.to },
            "同一通貨ペアが保存された: \(store.writtenPairs)"
        )
    }

    // C2 (M3): renamed from `testAmountChangeDoesNotTouchStoredPair` — that
    // name read as covering both amount-change paths, but it only exercised
    // the non-batch `inputAmount =` setter. `inputAmount`'s `didSet` only
    // calls `scheduleConversion()`, never `persistCurrencyPair()`, so this
    // path truly never touches the store. `batchUpdate(amount:)` is
    // different (see below) — it does write, redundantly but harmlessly.
    func testInputAmountDidSetDoesNotTouchStoredPair() {
        let store = RecordingConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
        )
        let sut = ConvertViewModel(modelContainer: container, stateStore: store)

        sut.inputAmount = "1234"

        XCTAssertTrue(store.writtenPairs.isEmpty, "金額の変更でペアを書き直す必要はない")
    }

    // C2 (M3): `batchUpdate(amount:)` unconditionally calls
    // `persistCurrencyPair()` at its tail, even when only `amount` was
    // passed and `from`/`to` are unchanged. This is a same-value re-write —
    // triaged in final-review.md (M3) as harmless, since a `UserDefaults`
    // `set` with an unchanged value doesn't fire observers or notify
    // observers of change. This test documents that the write happens
    // (unlike the non-batch path above) while confirming it doesn't
    // corrupt the stored pair.
    func testBatchUpdateAmountOnlyRewritesSamePairRedundantly() {
        let store = RecordingConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
        )
        let sut = ConvertViewModel(modelContainer: container, stateStore: store)

        sut.batchUpdate(amount: "1234")

        XCTAssertEqual(
            store.writtenPairs, [CurrencyPair(from: "USD", to: "JPY")],
            "batchUpdate(amount:) は同じペアを冗長に書き直すが、値は変わらないはず"
        )
    }

    // MARK: - A2 (I2): In-flight conversions must not read stale live state
    //
    // `convert()` captures `fromCurrency`/`toCurrency` when it calls
    // `service.convert(...)`, then awaits. If the user changes the pair
    // while that await is in flight, the *result* still belongs to the
    // pair it was requested for — but `autoSaveToHistory` /
    // `WidgetDataService.saveConversion` used to re-read the (by-then
    // changed) instance properties `fromCurrency`/`toCurrency`, mislabeling
    // the recorded history entry with the new pair instead of the one that
    // was actually converted.

    func testInFlightConversionRecordsHistoryUnderRequestedPairNotChangedPair() async throws {
        // Only USD→JPY resolves. If the stray conversion scheduled by the
        // `toCurrency` mutation below (USD→GBP) reaches `convert()` before
        // this assertion runs, it throws (no rate for GBP) and writes no
        // history — so the count/labeling assertions are timing-independent
        // rather than racing against the debounce window.
        let mock = MockCurrencyService(rates: ["JPY": 150.0], convertDelayNanoseconds: 150_000_000)
        let store = InMemoryConversionStateStore(lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY"))
        let sut = ConvertViewModel(service: mock, stateStore: store)
        sut.modelContext = container.mainContext
        sut.inputAmount = "100"

        // Call convert() directly (not through scheduleConversion) so this
        // task's lifetime is controlled by us, not by the debounce/cancel
        // machinery — isolates the "use the result's own currency codes"
        // fix from the separate Task-cancellation fix below.
        let convertTask = Task { await sut.convert() }
        try await Task.sleep(for: .milliseconds(30))
        sut.toCurrency = "GBP" // user changes the pair while USD→JPY is in flight

        await convertTask.value

        let entries = try container.mainContext.fetch(FetchDescriptor<ConversionHistory>())
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.fromUnitSymbol, "USD")
        XCTAssertEqual(entries.first?.toUnitSymbol, "JPY", "await中の通貨変更が、実際にリクエストしたペアのラベルを書き換えてはいけない")
    }

    func testCancelledConversionDoesNotOverwriteState() async throws {
        let mock = MockCurrencyService(rates: ["JPY": 150.0], convertDelayNanoseconds: 50_000_000)
        let store = InMemoryConversionStateStore(lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY"))
        let sut = ConvertViewModel(service: mock, stateStore: store)
        sut.inputAmount = "100"

        let convertTask = Task { await sut.convert() }
        try await Task.sleep(for: .milliseconds(10))
        convertTask.cancel()
        try await Task.sleep(for: .milliseconds(100)) // let the delayed mock result resolve

        XCTAssertNil(sut.convertedAmount, "キャンセル後に届いた結果で状態を書き換えてはいけない")
        XCTAssertNil(sut.rate)
        XCTAssertEqual(mock.convertCallCount, 1, "想定外の2回目の変換が先に完了したのではなく、意図した1回がキャンセルされたことを確認する")
    }

    // MARK: - GPS Suggestion

    private func makeViewModel(
        pair: CurrencyPair = CurrencyPair(from: "USD", to: "JPY"),
        suggestedCountry: String? = nil
    ) -> (ConvertViewModel, InMemoryConversionStateStore) {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: pair,
            lastSuggestedCountryCode: suggestedCountry
        )
        return (ConvertViewModel(modelContainer: container, stateStore: store), store)
    }

    func testSuggestsWhenCountryIsNew() {
        let (sut, _) = makeViewModel()

        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")

        XCTAssertEqual(sut.suggestedCurrency, "EUR")
        XCTAssertEqual(sut.suggestedCountryCode, "FR")
        XCTAssertEqual(sut.toCurrency, "JPY", "提案しただけで勝手に切り替わってはいけない")
    }

    func testDoesNotSuggestForAlreadySuggestedCountry() {
        let (sut, _) = makeViewModel(suggestedCountry: "FR")

        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")

        XCTAssertNil(sut.suggestedCurrency)
        XCTAssertEqual(sut.gpsDetectedCurrency, "EUR", "提案を出さない場合でも GPS インジケータ用の検出通貨は記録する")
    }

    func testDoesNotSuggestWhenCurrencyAlreadySelected() {
        let (sut, _) = makeViewModel(pair: CurrencyPair(from: "USD", to: "EUR"))

        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")

        XCTAssertNil(sut.suggestedCurrency)
    }

    func testDoesNotSuggestWhenCurrencyMatchesSourceCurrency() {
        let (sut, _) = makeViewModel(pair: CurrencyPair(from: "JPY", to: "USD"))

        sut.evaluateGPSDetection(countryCode: "JP", currencyCode: "JPY")

        XCTAssertNil(sut.suggestedCurrency, "変換元と同じ通貨を提案すると JPY→JPY になってしまう")
        XCTAssertNil(sut.suggestedCountryCode)
        XCTAssertEqual(sut.gpsDetectedCurrency, "JPY", "提案しない場合でも検出結果自体は記録する")
    }

    func testAcceptingSuggestionSwitchesAndRecordsCountry() {
        let (sut, store) = makeViewModel()
        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")

        sut.acceptSuggestion()

        XCTAssertEqual(sut.toCurrency, "EUR")
        XCTAssertEqual(store.lastSuggestedCountryCode, "FR")
        XCTAssertNil(sut.suggestedCurrency)
        XCTAssertNil(sut.suggestedCountryCode)
    }

    func testAcceptingSuggestionPersistsNewPair() {
        let (sut, store) = makeViewModel()
        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")

        sut.acceptSuggestion()

        XCTAssertEqual(store.lastCurrencyPair, CurrencyPair(from: "USD", to: "EUR"))
    }

    func testDismissingSuggestionRecordsCountryWithoutSwitching() {
        let (sut, store) = makeViewModel()
        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")

        sut.dismissSuggestion()

        XCTAssertEqual(sut.toCurrency, "JPY")
        XCTAssertEqual(store.lastSuggestedCountryCode, "FR")
        XCTAssertNil(sut.suggestedCurrency)
    }

    func testSuggestsAgainAfterMovingToDifferentCountry() {
        let (sut, _) = makeViewModel()

        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")
        sut.dismissSuggestion()
        sut.evaluateGPSDetection(countryCode: "GB", currencyCode: "GBP")

        XCTAssertEqual(sut.suggestedCurrency, "GBP")
        XCTAssertEqual(sut.suggestedCountryCode, "GB")
    }

    // MARK: - Swap clears the whole rate-line state

    /// `lastUpdated` / `isOffline` describe the fetch that produced `rate`,
    /// and ConvertScreen renders them independently. Clearing only `rate`
    /// would leave "updated N minutes ago" floating where the rate line was.
    func testSwapWithoutOptimisticValueClearsRateLineStateTogether() async {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
        )
        let mock = MockCurrencyService(
            rates: ["JPY": 150.0],
            isOffline: true,
            lastUpdated: Date()
        )
        let sut = ConvertViewModel(service: mock, stateStore: store)

        await sut.fetchInitialRate()
        XCTAssertEqual(sut.rate, 150.0)
        XCTAssertNotNil(sut.lastUpdated)

        // No input, so there is nothing to invert and the optimistic
        // branch is skipped.
        sut.swapCurrencies()

        XCTAssertNil(sut.rate)
        XCTAssertNil(sut.lastUpdated, "レートを消したなら更新時刻も残してはいけない")
        XCTAssertFalse(sut.isOffline, "レートを消したならオフライン表示も残してはいけない")
    }

    // MARK: - 数式入力（= で確定する方式）

    func testFormulaWithTwoDecimalsIsAccepted() {
        // 旧 isValidInput は文字列全体で小数点1つまでだったのでこれを弾いた。
        vm.inputAmount = "1.5+2.5"
        XCTAssertEqual(vm.inputAmount, "1.5+2.5")
    }

    /// `convert()` / `commitFormula()` を呼ぶテストは MockCurrencyService を注入すること。
    /// setUp の共有 `vm` は DIContainer 経由で実 CurrencyService を解決するため、
    /// ネットワークに出て遅く不安定になる。式を入力中は convert() が
    /// refreshRate() を走らせ、オフラインではその catch が errorMessage を立てるので、
    /// 「入力途中はエラーではない」の検証が実サービスでは成立しない。
    private func makeFormulaViewModel() -> ConvertViewModel {
        ConvertViewModel(
            service: MockCurrencyService(rates: ["JPY": 150.0]),
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
            )
        )
    }

    func testFormulaIsNotEvaluatedUntilCommitted() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "2+3"
        await sut.convert()
        XCTAssertTrue(sut.isFormulaPending)
        XCTAssertNil(sut.convertedAmount, "= を押すまで換算しない")
        XCTAssertEqual(sut.formattedResult, "―")
        XCTAssertEqual(sut.formattedInput, "2+3")
        XCTAssertNil(sut.errorMessage)
    }

    func testPendingFormulaShowsDisplayOperators() {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "12*3"
        XCTAssertEqual(sut.formattedInput, "12×3")
    }

    func testPendingFormulaStillShowsTheRate() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "2+3"
        await sut.convert()
        XCTAssertEqual(sut.rate ?? 0, 150, accuracy: 0.001, "レート行は消さない")
    }

    func testCommitReplacesTheExpressionWithItsValue() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "120+35+48"
        await sut.commitFormula()
        XCTAssertEqual(sut.inputAmount, "203", "末尾の .00 は付けない（続けて数字を打つと 203.003 になるため）")
        XCTAssertFalse(sut.isFormulaPending)
    }

    func testCommitRoundsToZeroDecimalsForJPY() async {
        let sut = ConvertViewModel(
            service: MockCurrencyService(rates: ["USD": 0.0067]),
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "JPY", to: "USD")
            )
        )
        sut.inputAmount = "100/3"
        await sut.commitFormula()
        XCTAssertEqual(sut.inputAmount, "33")
    }

    /// 小数2桁で丸めたあと、末尾の0だけを落とす。
    func testCommitKeepsMeaningfulDecimalsAndDropsTrailingZeros() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "1.1+1.1"
        await sut.commitFormula()
        XCTAssertEqual(sut.inputAmount, "2.2")

        sut.inputAmount = "100/3"
        await sut.commitFormula()
        XCTAssertEqual(sut.inputAmount, "33.33")
    }

    /// 暗号通貨・貴金属は小数2桁で丸めると値が消える（0.001×3 → 0.00）。
    func testCommitKeepsCryptoDecimals() async {
        let sut = ConvertViewModel(
            service: MockCurrencyService(rates: ["USD": 50000.0]),
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "BTC", to: "USD")
            )
        )
        XCTAssertEqual(sut.fromCurrency, "BTC")
        sut.inputAmount = "0.001*3"
        await sut.commitFormula()
        XCTAssertEqual(sut.inputAmount, "0.003")
    }

    func testCommittedValueIsConverted() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "2+3"
        await sut.commitFormula()
        await sut.convert()
        XCTAssertEqual(sut.convertedAmount ?? 0, 750, accuracy: 0.001)
    }

    func testCommitOnPlainNumberDoesNothing() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "120"
        await sut.commitFormula()
        XCTAssertEqual(sut.inputAmount, "120")
    }

    func testCommitOnUnfinishedFormulaDoesNothing() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "120+"
        await sut.commitFormula()
        XCTAssertEqual(sut.inputAmount, "120+")
        XCTAssertNil(sut.errorMessage, "入力途中はエラーではない")
    }

    func testDivisionByZeroSetsErrorMessage() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "120/0"
        await sut.commitFormula()
        XCTAssertEqual(sut.inputAmount, "120/0", "式は残る")
        XCTAssertNotNil(sut.errorMessage)
    }

    /// FormulaError.errorDescription は英語リテラルなので UI に出さない。
    /// 8言語対応済みの error.division.zero（AppError）を通すこと。
    func testDivisionByZeroErrorMessageIsLocalized() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "120/0"
        await sut.commitFormula()
        XCTAssertEqual(sut.errorMessage, AppError.divisionByZero.errorDescription)
    }

    /// 入力欄は先頭の `-` を受け付けないので、負の答えは書き戻せない。
    /// 式をそのまま残す（クラッシュも無言の0もしない）。
    func testCommitWithNegativeResultLeavesTheExpression() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "5-10"
        await sut.commitFormula()
        XCTAssertEqual(sut.inputAmount, "5-10")
    }

    /// 平文の入力上限（15文字）を超える答えも書き戻せないので、式を残す。
    func testCommitWithOversizedResultLeavesTheExpression() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "999999999*999999999"
        await sut.commitFormula()
        XCTAssertEqual(sut.inputAmount, "999999999*999999999")
    }

    /// 評価を待つ間に入力が進んだら、古い答えで上書きしない。
    /// 評価を差し替えて「評価中」で止め、その間に入力を進めてから評価を終わらせる。
    func testCommitDoesNotOverwriteInputTypedDuringEvaluation() async {
        let gate = EvaluationGate()
        let sut = ConvertViewModel(
            service: MockCurrencyService(rates: ["JPY": 150.0]),
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
            ),
            evaluateFormula: { _ in await gate.wait() }
        )
        sut.inputAmount = "2+3"
        let task = Task { await sut.commitFormula() }
        await gate.waitUntilStarted()
        sut.inputAmount = "2+34"
        await gate.finish(returning: 5)
        await task.value
        XCTAssertEqual(sut.inputAmount, "2+34")
    }

    func testSwapWhileFormulaPendingKeepsTheExpression() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "2+3"
        await sut.convert()
        sut.swapCurrencies()
        await sut.convert()
        XCTAssertEqual(sut.inputAmount, "2+3")
        XCTAssertEqual(sut.fromCurrency, "JPY")
        XCTAssertNil(sut.convertedAmount)
        XCTAssertEqual(sut.formattedResult, "―")
    }

    /// 演算子を打った直後（デバウンス前）は、直前の平文の換算結果がまだ残っている。
    /// その状態で入れ替えても、楽観更新で式を消してはいけない。
    func testSwapRightAfterTypingAnOperatorKeepsTheExpression() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "100"
        await sut.convert()
        XCTAssertEqual(sut.convertedAmount ?? 0, 15000, accuracy: 0.001)

        sut.inputAmount = "100+5"   // convert() はまだ走っていない
        sut.swapCurrencies()

        XCTAssertEqual(sut.inputAmount, "100+5")
        XCTAssertEqual(sut.formattedResult, "―")
    }

    // MARK: - カメラで読んだ金額

    /// 円は小数のない通貨なので、1234.00 ではなく 1234 と入れる。
    func testApplyScannedValueWritesZeroDecimalCurrencyWithoutDecimals() {
        let sut = makeFormulaViewModel()
        sut.applyScannedValue(1234, from: "JPY", to: "USD")
        XCTAssertEqual(sut.fromCurrency, "JPY")
        XCTAssertEqual(sut.toCurrency, "USD")
        XCTAssertEqual(sut.inputAmount, "1234")
    }

    func testApplyScannedValueDropsTrailingZeros() {
        let sut = makeFormulaViewModel()
        sut.applyScannedValue(12.5, from: "USD", to: "JPY")
        XCTAssertEqual(sut.inputAmount, "12.5")
    }

    /// 小数2桁で書くと 0.00 になって値が消える。
    func testApplyScannedValueKeepsCryptoDecimals() {
        let sut = makeFormulaViewModel()
        sut.applyScannedValue(0.00123, from: "BTC", to: "USD")
        XCTAssertEqual(sut.inputAmount, "0.00123")
    }

    /// 履歴に残るのは式ではなく確定後の値。入力中は残さない。
    func testCommittedFormulaIsSavedToHistoryAsItsValue() async throws {
        let sut = makeFormulaViewModel()
        sut.modelContext = container.mainContext
        sut.inputAmount = "2+3"
        await sut.convert()
        XCTAssertEqual(try container.mainContext.fetch(FetchDescriptor<ConversionHistory>()).count, 0,
                       "入力中は履歴に残さない")
        await sut.commitFormula()
        await sut.convert()
        let entries = try container.mainContext.fetch(FetchDescriptor<ConversionHistory>())
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.fromValue ?? 0, 5, accuracy: 0.001)
    }
}

/// 数式の評価を任意のところで止めておくための部品。
private actor EvaluationGate {
    private var started: CheckedContinuation<Void, Never>?
    private var hasStarted = false
    private var result: CheckedContinuation<Double, Never>?

    func wait() async -> Double {
        hasStarted = true
        started?.resume()
        started = nil
        return await withCheckedContinuation { result = $0 }
    }

    func waitUntilStarted() async {
        if hasStarted { return }
        await withCheckedContinuation { started = $0 }
    }

    func finish(returning value: Double) {
        result?.resume(returning: value)
        result = nil
    }
}
