import XCTest
@testable import Kanverta

final class SharingServiceTests: XCTestCase {

    // MARK: - 1. Basic format with rate

    func testFormatForShareWithRate() {
        let resultWithRate = SharingService.formatForShare(
            from: "USD", to: "EUR",
            fromValue: 100, toValue: 92.5,
            rate: 0.925
        )
        let resultWithoutRate = SharingService.formatForShare(
            from: "USD", to: "EUR",
            fromValue: 100, toValue: 92.5
        )

        // Should contain the conversion pair
        XCTAssertTrue(resultWithRate.contains("USD"), "Should contain from currency code")
        XCTAssertTrue(resultWithRate.contains("EUR"), "Should contain to currency code")
        // When rate is provided, the output should be longer (includes rate info in parentheses)
        XCTAssertGreaterThan(resultWithRate.count, resultWithoutRate.count,
                              "Result with rate should be longer than without rate")
        // The rate value formatted string should appear somewhere in the output
        XCTAssertTrue(resultWithRate.contains("("), "Rate info should be wrapped in parentheses")
    }

    // MARK: - 2. Format without rate

    func testFormatForShareWithoutRate() {
        let result = SharingService.formatForShare(
            from: "USD", to: "JPY",
            fromValue: 1, toValue: 150.25
        )

        XCTAssertTrue(result.contains("USD"), "Should contain from currency code")
        XCTAssertTrue(result.contains("JPY"), "Should contain to currency code")
        // Should NOT contain rate info
        XCTAssertFalse(result.contains("Rate:"),
                        "Should not contain 'Rate:' when rate is nil")
    }

    // MARK: - 3. Zero values

    func testFormatForShareWithZeroValues() {
        let result = SharingService.formatForShare(
            from: "USD", to: "EUR",
            fromValue: 0, toValue: 0,
            rate: 0.925
        )

        XCTAssertTrue(result.contains("USD"), "Should contain from currency even with zero values")
        XCTAssertTrue(result.contains("EUR"), "Should contain to currency even with zero values")
        // The formatted text should still be non-empty and well-formed
        XCTAssertFalse(result.isEmpty, "Result should not be empty")
    }

    // MARK: - 4. Large numbers

    func testFormatForShareWithLargeNumbers() {
        let result = SharingService.formatForShare(
            from: "JPY", to: "USD",
            fromValue: 1_000_000, toValue: 6666.67,
            rate: 0.00666667
        )

        XCTAssertTrue(result.contains("JPY"), "Should contain from currency code")
        XCTAssertTrue(result.contains("USD"), "Should contain to currency code")
        XCTAssertFalse(result.isEmpty, "Result should not be empty for large numbers")
    }

    // MARK: - 5. Small decimal values

    func testFormatForShareWithSmallDecimalValues() {
        let result = SharingService.formatForShare(
            from: "BTC", to: "USD",
            fromValue: 0.001, toValue: 65.0,
            rate: 65000.0
        )

        XCTAssertTrue(result.contains("BTC"), "Should contain from currency code")
        XCTAssertTrue(result.contains("USD"), "Should contain to currency code")
        XCTAssertFalse(result.isEmpty, "Result should not be empty for small decimals")
    }

    // MARK: - 6. Contains app name "Kanverta"

    func testFormatForShareContainsAppName() {
        let result = SharingService.formatForShare(
            from: "USD", to: "EUR",
            fromValue: 100, toValue: 92.5
        )

        XCTAssertTrue(result.contains(AppConstants.appName),
                       "Shared text should contain the app name '\(AppConstants.appName)'")
    }

    // MARK: - 7. Contains "via" text

    func testFormatForShareContainsViaText() {
        let result = SharingService.formatForShare(
            from: "USD", to: "EUR",
            fromValue: 100, toValue: 92.5
        )

        XCTAssertTrue(result.contains("via"),
                       "Shared text should contain 'via' attribution text")
    }

    // MARK: - 8. Different currency codes (JPY, EUR)

    func testFormatForShareWithDifferentCurrencyCodes() {
        let result = SharingService.formatForShare(
            from: "JPY", to: "EUR",
            fromValue: 10000, toValue: 61.5,
            rate: 0.00615
        )

        XCTAssertTrue(result.contains("JPY"), "Should contain JPY")
        XCTAssertTrue(result.contains("EUR"), "Should contain EUR")
        XCTAssertTrue(result.contains("="), "Should contain '=' between conversion values")
        XCTAssertTrue(result.contains("via"), "Should contain 'via' attribution")
        XCTAssertTrue(result.contains(AppConstants.appName), "Should contain app name")
    }
}
