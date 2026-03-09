import XCTest
@testable import Kanverta

final class NumberFormattingHelperTests: XCTestCase {

    // MARK: - formatAmount

    func testFormatAmountStandardCurrency() {
        let result = NumberFormattingHelper.formatAmount(1234.56, currencyCode: "USD")
        XCTAssertEqual(result, "1,234.56")
    }

    func testFormatAmountZeroDecimalCurrency() {
        let result = NumberFormattingHelper.formatAmount(1500.0, currencyCode: "JPY")
        XCTAssertEqual(result, "1,500")
    }

    func testFormatAmountZeroDecimalKRW() {
        let result = NumberFormattingHelper.formatAmount(50000.0, currencyCode: "KRW")
        XCTAssertEqual(result, "50,000")
    }

    func testFormatAmountZeroValue() {
        let result = NumberFormattingHelper.formatAmount(0.0, currencyCode: "USD")
        XCTAssertEqual(result, "0.00")
    }

    func testFormatAmountSmallDecimal() {
        let result = NumberFormattingHelper.formatAmount(0.01, currencyCode: "EUR")
        XCTAssertEqual(result, "0.01")
    }

    func testFormatAmountLargeNumber() {
        let result = NumberFormattingHelper.formatAmount(1000000.99, currencyCode: "GBP")
        XCTAssertEqual(result, "1,000,000.99")
    }

    func testFormatAmountRoundsToTwoDecimals() {
        let result = NumberFormattingHelper.formatAmount(1.999, currencyCode: "USD")
        XCTAssertEqual(result, "2.00")
    }

    // MARK: - formatRawAmount

    func testFormatRawAmountStandardCurrency() {
        let result = NumberFormattingHelper.formatRawAmount(1234.56, currencyCode: "USD")
        XCTAssertEqual(result, "1234.56")
    }

    func testFormatRawAmountZeroDecimalCurrency() {
        let result = NumberFormattingHelper.formatRawAmount(1500.0, currencyCode: "JPY")
        XCTAssertEqual(result, "1500")
    }

    func testFormatRawAmountNoGroupingSeparators() {
        let result = NumberFormattingHelper.formatRawAmount(1000000.0, currencyCode: "EUR")
        XCTAssertFalse(result.contains(","))
    }

    // MARK: - formatRate

    func testFormatRateHighValue() {
        // rate >= 1 uses rateFormatterHigh (2-4 decimals)
        let result = NumberFormattingHelper.formatRate(150.1234)
        XCTAssertTrue(result.contains("150"))
    }

    func testFormatRateMidValue() {
        // rate >= 0.01 and < 1 uses rateFormatterMid (4 decimals)
        let result = NumberFormattingHelper.formatRate(0.8765)
        XCTAssertTrue(result.contains("0.8765"))
    }

    func testFormatRateLowValue() {
        // rate < 0.01 uses rateFormatterLow (6 decimals)
        let result = NumberFormattingHelper.formatRate(0.001234)
        XCTAssertTrue(result.contains("0.001234"))
    }

    func testFormatRateExactlyOne() {
        let result = NumberFormattingHelper.formatRate(1.0)
        XCTAssertTrue(result.contains("1"))
    }

    func testFormatRateExactlyPointZeroOne() {
        // Boundary: 0.01 should use mid formatter
        let result = NumberFormattingHelper.formatRate(0.01)
        XCTAssertTrue(result.contains("0.01"))
    }

    // MARK: - formatDecimal

    func testFormatDecimalDefault() {
        let result = NumberFormattingHelper.formatDecimal(1234.5678)
        // Default maxDecimals is 2
        XCTAssertEqual(result, "1,234.57")
    }

    func testFormatDecimalCustomMaxDecimals() {
        let result = NumberFormattingHelper.formatDecimal(1.23456, maxDecimals: 4)
        XCTAssertEqual(result, "1.2346")
    }

    func testFormatDecimalZeroDecimals() {
        let result = NumberFormattingHelper.formatDecimal(1234.5678, maxDecimals: 0)
        XCTAssertEqual(result, "1,235")
    }

    func testFormatDecimalWholeNumber() {
        let result = NumberFormattingHelper.formatDecimal(1000.0)
        XCTAssertEqual(result, "1,000")
    }

    // MARK: - formatInputDisplay

    func testFormatInputDisplayEmpty() {
        XCTAssertEqual(NumberFormattingHelper.formatInputDisplay(""), "0")
    }

    func testFormatInputDisplaySimpleNumber() {
        XCTAssertEqual(NumberFormattingHelper.formatInputDisplay("5"), "5")
    }

    func testFormatInputDisplayThousands() {
        XCTAssertEqual(NumberFormattingHelper.formatInputDisplay("1000"), "1,000")
    }

    func testFormatInputDisplayMillions() {
        XCTAssertEqual(NumberFormattingHelper.formatInputDisplay("1000000"), "1,000,000")
    }

    func testFormatInputDisplayWithDecimal() {
        let result = NumberFormattingHelper.formatInputDisplay("12345.67")
        XCTAssertEqual(result, "12,345.67")
    }

    func testFormatInputDisplayDecimalPointOnly() {
        let result = NumberFormattingHelper.formatInputDisplay("100.")
        XCTAssertEqual(result, "100.")
    }

    func testFormatInputDisplayInvalidText() {
        XCTAssertEqual(NumberFormattingHelper.formatInputDisplay("abc"), "abc")
    }

    func testFormatInputDisplayDecimalWithTrailingZeros() {
        let result = NumberFormattingHelper.formatInputDisplay("123.40")
        XCTAssertEqual(result, "123.40")
    }
}
