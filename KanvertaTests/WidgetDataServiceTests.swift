import XCTest
@testable import Kanverta

final class WidgetDataServiceTests: XCTestCase {

    // MARK: - Quick Convert Save/Load

    func testSaveAndLoadQuickConvert() {
        // Save a conversion
        WidgetDataService.saveConversion(from: "EUR", to: "USD", rate: 1.085, previousRate: 1.080)

        // Load and verify
        let data = WidgetDataService.loadQuickConvert()
        XCTAssertEqual(data.fromCurrency, "EUR")
        XCTAssertEqual(data.toCurrency, "USD")
        XCTAssertEqual(data.rate, 1.085, accuracy: 0.001)
    }

    // MARK: - Lock Screen Data

    func testLoadLockScreenData() {
        // Save a conversion first
        WidgetDataService.saveConversion(from: "GBP", to: "JPY", rate: 193.25, previousRate: 192.50)

        // Load lock screen data and verify formatting
        let lockData = WidgetDataService.loadLockScreen()
        XCTAssertEqual(lockData.pair, "GBP/JPY")
        XCTAssertEqual(lockData.rate, "193.25")
    }

    // MARK: - Placeholder Fallback

    func testPlaceholderWhenNoData() {
        // When no data has been saved to a fresh defaults suite, loadQuickConvert returns placeholder
        let placeholder = QuickConvertData.placeholder
        XCTAssertEqual(placeholder.fromCurrency, "USD")
        XCTAssertEqual(placeholder.toCurrency, "JPY")
        XCTAssertEqual(placeholder.rate, 0)
    }

    /// ウィジェットの入れ替えボタンは通貨名だけを入れ替え、レートはそのまま
    /// だった（1 USD = 159.5 JPY を入れ替えると「1 JPY → 159.5 USD」）。
    func testSwapPairInvertsRatesAndHistory() {
        WidgetDataService.saveConversion(from: "USD", to: "JPY", rate: 160, previousRate: 150)
        WidgetDataService.swapPair()

        let data = WidgetDataService.loadRateTracker()
        XCTAssertEqual(data.fromCurrency, "JPY")
        XCTAssertEqual(data.toCurrency, "USD")
        XCTAssertEqual(data.currentRate, 1.0 / 160, accuracy: 1e-12)
        XCTAssertEqual(data.previousRate, 1.0 / 150, accuracy: 1e-12)
        XCTAssertEqual(data.rateHistory.last ?? 0, 1.0 / 160, accuracy: 1e-12)

        WidgetDataService.swapPair()
        XCTAssertEqual(WidgetDataService.loadRateTracker().currentRate, 160, accuracy: 1e-9)
    }

    // MARK: - Rate fetched by the widget

    func testFetchedRateUpdatesCurrentPreviousAndHistory() {
        WidgetDataService.saveConversion(from: "USD", to: "JPY", rate: 150, previousRate: 149)
        let before = WidgetDataService.loadRateTracker().rateHistory.count
        WidgetDataService.applyFetchedRate(155, from: "USD", to: "JPY")
        let data = WidgetDataService.loadRateTracker()
        XCTAssertEqual(data.currentRate, 155)
        XCTAssertEqual(data.previousRate, 150)
        XCTAssertEqual(data.rateHistory.last, 155)
        XCTAssertEqual(data.rateHistory.count, min(before + 1, 10))
    }

    func testFetchedRateForOtherPairIsIgnored() {
        WidgetDataService.saveConversion(from: "USD", to: "JPY", rate: 150, previousRate: 149)
        WidgetDataService.applyFetchedRate(0.9, from: "USD", to: "EUR")
        XCTAssertEqual(WidgetDataService.loadQuickConvert().rate, 150)
    }

    func testUnchangedFetchedRateOnlyRefreshesTimestamp() {
        WidgetDataService.saveConversion(from: "USD", to: "JPY", rate: 150, previousRate: 149)
        let history = WidgetDataService.loadRateTracker().rateHistory
        let later = Date().addingTimeInterval(120)
        WidgetDataService.applyFetchedRate(150, from: "USD", to: "JPY", now: later)
        let data = WidgetDataService.loadRateTracker()
        XCTAssertEqual(data.previousRate, 149)
        XCTAssertEqual(data.rateHistory, history)
        XCTAssertEqual(WidgetDataService.loadQuickConvert().lastUpdated.timeIntervalSince1970, later.timeIntervalSince1970, accuracy: 1)
    }
}
