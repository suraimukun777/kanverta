import XCTest
@testable import Kanverta

/// Tests for SharedConstants and WidgetDataService shared data types.
final class SharedConstantsTests: XCTestCase {

    // MARK: - App Group ID

    func testAppGroupID() {
        XCTAssertEqual(SharedConstants.appGroupID, "group.com.kanverta.shared")
        XCTAssertTrue(SharedConstants.appGroupID.hasPrefix("group."))
    }

    // MARK: - Zero Decimal Currencies - Comprehensive

    func testZeroDecimalCurrenciesContainsAll() {
        let expected: Set<String> = [
            "JPY", "KRW", "VND", "IDR", "CLP", "ISK", "HUF", "TWD",
            "BIF", "CDF", "DJF", "GNF", "KMF", "MGA", "PYG", "RWF",
            "UGX", "VUV", "XAF", "XOF", "XPF",
        ]
        XCTAssertEqual(SharedConstants.zeroDecimalCurrencies, expected)
    }

    func testZeroDecimalCurrenciesCount() {
        XCTAssertEqual(SharedConstants.zeroDecimalCurrencies.count, 21)
    }

    func testZeroDecimalCurrenciesDoesNotContainDecimalCurrencies() {
        let decimalCurrencies = ["USD", "EUR", "GBP", "CHF", "AUD", "CAD", "CNY", "INR", "BRL", "MXN"]
        for currency in decimalCurrencies {
            XCTAssertFalse(SharedConstants.zeroDecimalCurrencies.contains(currency),
                          "\(currency) should NOT be in zeroDecimalCurrencies")
        }
    }

    // MARK: - Widget Keys

    func testWidgetKeyValues() {
        XCTAssertEqual(SharedConstants.WidgetKey.fromCurrency, "widget.fromCurrency")
        XCTAssertEqual(SharedConstants.WidgetKey.toCurrency, "widget.toCurrency")
        XCTAssertEqual(SharedConstants.WidgetKey.currentRate, "widget.currentRate")
        XCTAssertEqual(SharedConstants.WidgetKey.previousRate, "widget.previousRate")
        XCTAssertEqual(SharedConstants.WidgetKey.rateHistory, "widget.rateHistory")
        XCTAssertEqual(SharedConstants.WidgetKey.lastUpdated, "widget.lastUpdated")
    }

    func testWidgetKeysHaveConsistentPrefix() {
        let keys = [
            SharedConstants.WidgetKey.fromCurrency,
            SharedConstants.WidgetKey.toCurrency,
            SharedConstants.WidgetKey.currentRate,
            SharedConstants.WidgetKey.previousRate,
            SharedConstants.WidgetKey.rateHistory,
            SharedConstants.WidgetKey.lastUpdated,
        ]
        for key in keys {
            XCTAssertTrue(key.hasPrefix("widget."),
                         "Key '\(key)' should have 'widget.' prefix")
        }
    }

    func testWidgetKeysAreUnique() {
        let keys = [
            SharedConstants.WidgetKey.fromCurrency,
            SharedConstants.WidgetKey.toCurrency,
            SharedConstants.WidgetKey.currentRate,
            SharedConstants.WidgetKey.previousRate,
            SharedConstants.WidgetKey.rateHistory,
            SharedConstants.WidgetKey.lastUpdated,
        ]
        XCTAssertEqual(keys.count, Set(keys).count, "All widget keys should be unique")
    }

    // MARK: - Shared Data Types

    func testQuickConvertDataPlaceholder() {
        let placeholder = QuickConvertData.placeholder
        XCTAssertEqual(placeholder.fromCurrency, "USD")
        XCTAssertEqual(placeholder.toCurrency, "JPY")
        XCTAssertEqual(placeholder.rate, 0)
    }

    func testRateTrackerDataPlaceholder() {
        let placeholder = RateTrackerData.placeholder
        XCTAssertEqual(placeholder.fromCurrency, "USD")
        XCTAssertEqual(placeholder.toCurrency, "JPY")
        XCTAssertEqual(placeholder.currentRate, 0)
        XCTAssertEqual(placeholder.previousRate, 0)
        XCTAssertTrue(placeholder.rateHistory.isEmpty)
    }

    func testLockScreenDataPlaceholder() {
        let placeholder = LockScreenData.placeholder
        XCTAssertEqual(placeholder.pair, "USD/JPY")
        XCTAssertEqual(placeholder.rate, "--")
    }
}
