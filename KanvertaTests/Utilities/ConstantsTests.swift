import XCTest
@testable import Kanverta

final class ConstantsTests: XCTestCase {

    // MARK: - API Constants

    func testAPIBaseURL() {
        XCTAssertEqual(AppConstants.API.frankfurterBaseURL, "https://api.frankfurter.app")
    }

    func testAPITimeouts() {
        XCTAssertEqual(AppConstants.API.requestTimeoutSeconds, 15)
        XCTAssertEqual(AppConstants.API.historicalRequestTimeoutSeconds, 20)
        XCTAssertGreaterThan(AppConstants.API.historicalRequestTimeoutSeconds,
                             AppConstants.API.requestTimeoutSeconds)
    }

    // MARK: - FormulaParser Constants

    func testFormulaParserLimits() {
        XCTAssertEqual(AppConstants.FormulaParser.maxInputLength, 500)
        XCTAssertEqual(AppConstants.FormulaParser.maxNestingDepth, 10)
        XCTAssertEqual(AppConstants.FormulaParser.maxTokenCount, 200)
        XCTAssertEqual(AppConstants.FormulaParser.maxNumberDigits, 18)
    }

    // MARK: - Currency Constants

    func testZeroDecimalCurrenciesContainsJPY() {
        XCTAssertTrue(AppConstants.Currency.zeroDecimalCurrencies.contains("JPY"))
    }

    func testZeroDecimalCurrenciesContainsKRW() {
        XCTAssertTrue(AppConstants.Currency.zeroDecimalCurrencies.contains("KRW"))
    }

    func testZeroDecimalCurrenciesDoesNotContainUSD() {
        XCTAssertFalse(AppConstants.Currency.zeroDecimalCurrencies.contains("USD"))
    }

    func testZeroDecimalCurrenciesDoesNotContainEUR() {
        XCTAssertFalse(AppConstants.Currency.zeroDecimalCurrencies.contains("EUR"))
    }

    // MARK: - Limits

    func testLimitsValues() {
        XCTAssertEqual(AppConstants.Limits.maxFavorites, 50)
        XCTAssertEqual(AppConstants.Limits.maxHistoryItems, 1000)
        XCTAssertEqual(AppConstants.Limits.maxAlerts, 20)
        XCTAssertEqual(AppConstants.Limits.defaultDecimalPlaces, 2)
        XCTAssertEqual(AppConstants.Limits.cacheExpirationHours, 1)
        XCTAssertEqual(AppConstants.Limits.maxInputLength, 15)
    }

    // MARK: - Timing

    func testTimingValues() {
        XCTAssertEqual(AppConstants.Timing.conversionDebounceMilliseconds, 300)
        XCTAssertEqual(AppConstants.Timing.backgroundRefreshIntervalSeconds, 3600)
    }

    // MARK: - Theme

    func testDefaultAccentColor() {
        XCTAssertEqual(AppConstants.Theme.defaultAccentColorHex, "#FF6B35")
    }

    // MARK: - App Identity

    func testAppName() {
        XCTAssertEqual(AppConstants.appName, "Kanverta")
    }

    func testAppGroupID() {
        XCTAssertEqual(SharedConstants.appGroupID, "group.com.kanverta.shared")
    }
}
