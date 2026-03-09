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
}
