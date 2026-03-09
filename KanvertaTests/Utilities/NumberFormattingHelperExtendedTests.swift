import XCTest
@testable import Kanverta

/// Extended tests for NumberFormattingHelper covering edge cases,
/// additional zero-decimal currencies, and formatting boundaries.
final class NumberFormattingHelperExtendedTests: XCTestCase {

    // MARK: - formatAmount Edge Cases

    func testFormatAmountNegativeValue() {
        let result = NumberFormattingHelper.formatAmount(-1234.56, currencyCode: "USD")
        XCTAssertTrue(result.contains("1,234.56"), "Should format absolute value with grouping")
        XCTAssertTrue(result.contains("-"), "Should contain negative sign")
    }

    func testFormatAmountVerySmallValue() {
        let result = NumberFormattingHelper.formatAmount(0.001, currencyCode: "USD")
        XCTAssertEqual(result, "0.00", "Very small value rounds to 0.00 for USD")
    }

    func testFormatAmountVeryLargeValue() {
        let result = NumberFormattingHelper.formatAmount(999999999.99, currencyCode: "USD")
        XCTAssertTrue(result.contains("999,999,999.99"))
    }

    func testFormatAmountZeroDecimalVND() {
        let result = NumberFormattingHelper.formatAmount(50000.0, currencyCode: "VND")
        XCTAssertEqual(result, "50,000")
    }

    func testFormatAmountZeroDecimalIDR() {
        let result = NumberFormattingHelper.formatAmount(150000.0, currencyCode: "IDR")
        XCTAssertEqual(result, "150,000")
    }

    func testFormatAmountZeroDecimalCLP() {
        let result = NumberFormattingHelper.formatAmount(12345.0, currencyCode: "CLP")
        XCTAssertEqual(result, "12,345")
    }

    func testFormatAmountStandardCurrencyEUR() {
        let result = NumberFormattingHelper.formatAmount(42.50, currencyCode: "EUR")
        XCTAssertEqual(result, "42.50")
    }

    func testFormatAmountStandardCurrencyGBP() {
        let result = NumberFormattingHelper.formatAmount(99.99, currencyCode: "GBP")
        XCTAssertEqual(result, "99.99")
    }

    // MARK: - formatRawAmount Edge Cases

    func testFormatRawAmountNegativeValue() {
        let result = NumberFormattingHelper.formatRawAmount(-50.25, currencyCode: "USD")
        XCTAssertEqual(result, "-50.25")
    }

    func testFormatRawAmountZeroDecimalVND() {
        let result = NumberFormattingHelper.formatRawAmount(100000.0, currencyCode: "VND")
        XCTAssertEqual(result, "100000")
    }

    func testFormatRawAmountLargeNumber() {
        let result = NumberFormattingHelper.formatRawAmount(1000000.50, currencyCode: "EUR")
        XCTAssertEqual(result, "1000000.50")
    }

    func testFormatRawAmountZero() {
        let result = NumberFormattingHelper.formatRawAmount(0.0, currencyCode: "USD")
        XCTAssertEqual(result, "0.00")
    }

    // MARK: - formatRate Edge Cases

    func testFormatRateZero() {
        let result = NumberFormattingHelper.formatRate(0.0)
        XCTAssertTrue(result.contains("0"))
    }

    func testFormatRateVeryHighValue() {
        let result = NumberFormattingHelper.formatRate(15000.0)
        XCTAssertTrue(result.contains("15"))
    }

    func testFormatRateVeryLowValue() {
        // Rate < 0.01 should use 6 decimal places
        let result = NumberFormattingHelper.formatRate(0.000001)
        XCTAssertTrue(result.contains("0.000001"))
    }

    func testFormatRateBoundaryJustAboveOne() {
        let result = NumberFormattingHelper.formatRate(1.0001)
        // Should use high formatter (2-4 decimals)
        XCTAssertTrue(result.contains("1.0001") || result.contains("1.00"))
    }

    func testFormatRateBoundaryJustBelowOne() {
        // 0.9999 is >= 0.01 and < 1 -> mid formatter (4 decimals)
        let result = NumberFormattingHelper.formatRate(0.9999)
        XCTAssertTrue(result.contains("0.9999"))
    }

    func testFormatRateBoundaryJustBelowPointZeroOne() {
        // 0.0099 < 0.01 -> low formatter (6 decimals)
        let result = NumberFormattingHelper.formatRate(0.0099)
        XCTAssertTrue(result.contains("0.009900") || result.contains("0.0099"))
    }

    // MARK: - formatDecimal Edge Cases

    func testFormatDecimalNegativeValue() {
        let result = NumberFormattingHelper.formatDecimal(-1234.56)
        XCTAssertTrue(result.contains("1,234.56"))
        XCTAssertTrue(result.contains("-"))
    }

    func testFormatDecimalZeroValue() {
        let result = NumberFormattingHelper.formatDecimal(0.0)
        XCTAssertEqual(result, "0")
    }

    func testFormatDecimalOneDecimalPlace() {
        let result = NumberFormattingHelper.formatDecimal(99.9, maxDecimals: 1)
        XCTAssertEqual(result, "99.9")
    }

    func testFormatDecimalSixDecimalPlaces() {
        let result = NumberFormattingHelper.formatDecimal(1.123456, maxDecimals: 6)
        XCTAssertEqual(result, "1.123456")
    }

    func testFormatDecimalRoundsUp() {
        let result = NumberFormattingHelper.formatDecimal(1.995, maxDecimals: 2)
        // 1.995 rounded to 2 decimals = 2.00 or 1.99 depending on floating-point
        let value = Double(result.replacingOccurrences(of: ",", with: ""))!
        XCTAssertTrue(value >= 1.99 && value <= 2.00)
    }

    func testFormatDecimalLargeNumberWithGrouping() {
        let result = NumberFormattingHelper.formatDecimal(1234567.89, maxDecimals: 2)
        XCTAssertTrue(result.contains(","), "Large numbers should have grouping separators")
    }

    // MARK: - formatInputDisplay Edge Cases

    func testFormatInputDisplayLeadingZeros() {
        // "007" should be treated as valid numeric input
        let result = NumberFormattingHelper.formatInputDisplay("007")
        XCTAssertEqual(result, "7")
    }

    func testFormatInputDisplayDecimalWithMultipleTrailingZeros() {
        let result = NumberFormattingHelper.formatInputDisplay("1.000")
        XCTAssertEqual(result, "1.000")
    }

    func testFormatInputDisplayJustDecimalPoint() {
        // A single "." is not parseable as Double
        let result = NumberFormattingHelper.formatInputDisplay(".")
        // Could return "." as-is since Double(".") is nil
        XCTAssertEqual(result, ".")
    }

    func testFormatInputDisplayHundreds() {
        let result = NumberFormattingHelper.formatInputDisplay("999")
        XCTAssertEqual(result, "999")
    }

    func testFormatInputDisplayTenMillions() {
        let result = NumberFormattingHelper.formatInputDisplay("10000000")
        XCTAssertEqual(result, "10,000,000")
    }

    func testFormatInputDisplayDecimalWithLargeIntegerPart() {
        let result = NumberFormattingHelper.formatInputDisplay("1000000.5")
        XCTAssertEqual(result, "1,000,000.5")
    }

    func testFormatInputDisplayZero() {
        let result = NumberFormattingHelper.formatInputDisplay("0")
        XCTAssertEqual(result, "0")
    }
}
