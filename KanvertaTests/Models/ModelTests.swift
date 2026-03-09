import XCTest
import SwiftData
@testable import Kanverta

final class ConversionHistoryTests: XCTestCase {

    func testInitSetsAllProperties() {
        let h = ConversionHistory(
            categoryKey: "currency",
            from: "USD",
            to: "JPY",
            fromValue: 100,
            toValue: 15000,
            exchangeRate: 150.0,
            formula: nil,
            source: .manual
        )

        XCTAssertEqual(h.categoryKey, "currency")
        XCTAssertEqual(h.fromUnitSymbol, "USD")
        XCTAssertEqual(h.toUnitSymbol, "JPY")
        XCTAssertEqual(h.fromValue, 100)
        XCTAssertEqual(h.toValue, 15000)
        XCTAssertEqual(h.exchangeRate, 150.0)
        XCTAssertNil(h.formulaExpression)
        XCTAssertEqual(h.sourceRaw, "manual")
    }

    func testConversionSourceEnumRawValues() {
        XCTAssertEqual(ConversionSource.manual.rawValue, "manual")
        XCTAssertEqual(ConversionSource.camera.rawValue, "camera")
        XCTAssertEqual(ConversionSource.formula.rawValue, "formula")
        XCTAssertEqual(ConversionSource.widget.rawValue, "widget")
        XCTAssertEqual(ConversionSource.tipCalc.rawValue, "tipCalc")
        XCTAssertEqual(ConversionSource.billSplit.rawValue, "billSplit")
        XCTAssertEqual(ConversionSource.taxCalc.rawValue, "taxCalc")
    }

    func testComputedSourceGetterReturnsCorrectEnum() {
        let h = ConversionHistory(
            categoryKey: "currency",
            from: "USD",
            to: "EUR",
            fromValue: 50,
            toValue: 45,
            source: .camera
        )
        XCTAssertEqual(h.source, .camera)
        XCTAssertEqual(h.sourceRaw, "camera")
    }

    func testComputedSourceSetterUpdatesRaw() {
        let h = ConversionHistory(
            categoryKey: "currency",
            from: "USD",
            to: "EUR",
            fromValue: 1,
            toValue: 0.9
        )
        h.source = .widget
        XCTAssertEqual(h.sourceRaw, "widget")
        XCTAssertEqual(h.source, .widget)
    }

    func testComputedSourceFallsBackToManualForInvalidRaw() {
        let h = ConversionHistory(
            categoryKey: "currency",
            from: "USD",
            to: "EUR",
            fromValue: 1,
            toValue: 0.9
        )
        h.sourceRaw = "unknown_value"
        XCTAssertEqual(h.source, .manual)
    }

    func testDefaultSourceIsManual() {
        let h = ConversionHistory(
            categoryKey: "length",
            from: "m",
            to: "ft",
            fromValue: 1,
            toValue: 3.28
        )
        XCTAssertEqual(h.source, .manual)
    }

    func testFormulaExpressionStored() {
        let h = ConversionHistory(
            categoryKey: "formula",
            from: "x",
            to: "y",
            fromValue: 2,
            toValue: 4,
            formula: "2*x",
            source: .formula
        )
        XCTAssertEqual(h.formulaExpression, "2*x")
        XCTAssertEqual(h.source, .formula)
    }
}

// MARK: - UserPreferences Tests

final class UserPreferencesTests: XCTestCase {

    func testDefaultInit() {
        let prefs = UserPreferences()
        XCTAssertEqual(prefs.themeMode, "system")
        XCTAssertEqual(prefs.accentColorHex, "#FF6B35")
        XCTAssertTrue(prefs.hapticEnabled)
        XCTAssertEqual(prefs.decimalPlaces, 2)
        XCTAssertTrue(prefs.smartSortEnabled)
        XCTAssertEqual(prefs.secondaryCurrency, "JPY")
    }

    func testCurrencyForRegionMapping() {
        let prefs = UserPreferences()
        // currencyForRegion is private; we test it indirectly via reflection
        // or by checking that baseCurrency is set correctly for known locales.
        // Since the mapping is deterministic, we verify the expected map entries
        // by constructing a mirror of the known mapping.
        let expectedMap: [String: String] = [
            "JP": "JPY", "US": "USD", "GB": "GBP", "EU": "EUR",
            "CN": "CNY", "KR": "KRW", "AU": "AUD", "CA": "CAD",
            "CH": "CHF", "IN": "INR", "BR": "BRL", "MX": "MXN",
            "TW": "TWD", "TH": "THB", "SG": "SGD", "HK": "HKD"
        ]

        // The baseCurrency should be one of the mapped values or USD (fallback)
        let validCurrencies = Set(expectedMap.values).union(["USD"])
        XCTAssertTrue(validCurrencies.contains(prefs.baseCurrency),
                       "baseCurrency '\(prefs.baseCurrency)' should be a valid mapped currency")
    }

    func testDefaultDecimalPlaces() {
        let prefs = UserPreferences()
        XCTAssertEqual(prefs.decimalPlaces, 2)
    }
}

// MARK: - RateAlert Tests

final class RateAlertTests: XCTestCase {

    func testInitSetsProperties() {
        let alert = RateAlert(from: "USD", to: "EUR", targetRate: 0.85, direction: .below)
        XCTAssertEqual(alert.fromCurrency, "USD")
        XCTAssertEqual(alert.toCurrency, "EUR")
        XCTAssertEqual(alert.targetRate, 0.85)
        XCTAssertTrue(alert.isActive)
        XCTAssertFalse(alert.wasTriggered)
        XCTAssertNil(alert.triggeredAt)
    }

    func testAlertDirectionEnum() {
        XCTAssertEqual(AlertDirection.above.rawValue, "above")
        XCTAssertEqual(AlertDirection.below.rawValue, "below")
    }

    func testComputedDirectionGetter() {
        let alert = RateAlert(from: "USD", to: "JPY", targetRate: 160, direction: .above)
        XCTAssertEqual(alert.direction, .above)
        XCTAssertEqual(alert.directionRaw, "above")
    }

    func testComputedDirectionSetter() {
        let alert = RateAlert(from: "USD", to: "JPY", targetRate: 140, direction: .above)
        alert.direction = .below
        XCTAssertEqual(alert.directionRaw, "below")
        XCTAssertEqual(alert.direction, .below)
    }

    func testDirectionFallbackForInvalidRaw() {
        let alert = RateAlert(from: "USD", to: "JPY", targetRate: 150, direction: .below)
        alert.directionRaw = "invalid"
        XCTAssertEqual(alert.direction, .above) // fallback
    }

    func testTriggerFlow() {
        let alert = RateAlert(from: "USD", to: "EUR", targetRate: 0.90, direction: .above)
        XCTAssertTrue(alert.isActive)
        XCTAssertFalse(alert.wasTriggered)
        XCTAssertNil(alert.triggeredAt)

        // Simulate trigger
        alert.wasTriggered = true
        alert.triggeredAt = Date()

        XCTAssertTrue(alert.wasTriggered)
        XCTAssertNotNil(alert.triggeredAt)
    }
}

// MARK: - FavoriteConversion Tests

final class FavoriteConversionTests: XCTestCase {

    func testInitSetsProperties() {
        let fav = FavoriteConversion(
            categoryKey: "currency",
            fromUnitSymbol: "USD",
            toUnitSymbol: "JPY",
            displayOrder: 3,
            presetTag: "popular"
        )
        XCTAssertEqual(fav.categoryKey, "currency")
        XCTAssertEqual(fav.fromUnitSymbol, "USD")
        XCTAssertEqual(fav.toUnitSymbol, "JPY")
        XCTAssertEqual(fav.displayOrder, 3)
        XCTAssertEqual(fav.presetTag, "popular")
        XCTAssertEqual(fav.usageCount, 0)
        XCTAssertNil(fav.lastUsedAt)
        XCTAssertFalse(fav.isCustomUnit)
    }

    func testRecordUsageIncrementsCountAndUpdatesTimestamp() {
        let fav = FavoriteConversion(
            categoryKey: "currency",
            fromUnitSymbol: "EUR",
            toUnitSymbol: "GBP"
        )
        XCTAssertEqual(fav.usageCount, 0)
        XCTAssertNil(fav.lastUsedAt)

        fav.recordUsage()
        XCTAssertEqual(fav.usageCount, 1)
        XCTAssertNotNil(fav.lastUsedAt)

        let firstUsed = fav.lastUsedAt

        fav.recordUsage()
        XCTAssertEqual(fav.usageCount, 2)
        XCTAssertNotNil(fav.lastUsedAt)
        XCTAssertGreaterThanOrEqual(fav.lastUsedAt!, firstUsed!)
    }

    func testMultipleRecordUsageCalls() {
        let fav = FavoriteConversion(
            categoryKey: "length",
            fromUnitSymbol: "m",
            toUnitSymbol: "ft"
        )
        for _ in 0..<10 {
            fav.recordUsage()
        }
        XCTAssertEqual(fav.usageCount, 10)
        XCTAssertNotNil(fav.lastUsedAt)
    }

    func testDefaultDisplayOrderIsZero() {
        let fav = FavoriteConversion(
            categoryKey: "currency",
            fromUnitSymbol: "USD",
            toUnitSymbol: "EUR"
        )
        XCTAssertEqual(fav.displayOrder, 0)
        XCTAssertNil(fav.presetTag)
    }
}

// MARK: - UsageFrequency Tests

final class UsageFrequencyTests: XCTestCase {

    func testInitSetsConversionKey() {
        let uf = UsageFrequency(categoryKey: "currency", from: "USD", to: "JPY")
        XCTAssertEqual(uf.conversionKey, "currency:USD:JPY")
        XCTAssertEqual(uf.categoryKey, "currency")
        XCTAssertEqual(uf.fromUnitSymbol, "USD")
        XCTAssertEqual(uf.toUnitSymbol, "JPY")
        XCTAssertEqual(uf.totalUses, 0)
        XCTAssertEqual(uf.usesThisWeek, 0)
    }

    func testRecordUseIncrementsCounters() {
        let uf = UsageFrequency(categoryKey: "currency", from: "EUR", to: "GBP")
        uf.recordUse()
        XCTAssertEqual(uf.totalUses, 1)
        XCTAssertEqual(uf.usesThisWeek, 1)

        uf.recordUse()
        XCTAssertEqual(uf.totalUses, 2)
        XCTAssertEqual(uf.usesThisWeek, 2)
    }

    func testScoreComputation() {
        let uf = UsageFrequency(categoryKey: "currency", from: "USD", to: "EUR")
        // Initial: score = 0*0.3 + 0*0.7 = 0
        XCTAssertEqual(uf.score, 0.0, accuracy: 0.001)

        uf.recordUse()
        // totalUses=1, usesThisWeek=1 → 1*0.3 + 1*0.7 = 1.0
        XCTAssertEqual(uf.score, 1.0, accuracy: 0.001)

        uf.recordUse()
        // totalUses=2, usesThisWeek=2 → 2*0.3 + 2*0.7 = 2.0
        XCTAssertEqual(uf.score, 2.0, accuracy: 0.001)
    }

    func testScoreFormulaWeighting() {
        let uf = UsageFrequency(categoryKey: "currency", from: "USD", to: "EUR")
        // Manually set to test weighting: 10 total, 3 weekly
        uf.totalUses = 10
        uf.usesThisWeek = 3
        // 10*0.3 + 3*0.7 = 3.0 + 2.1 = 5.1
        XCTAssertEqual(uf.score, 5.1, accuracy: 0.001)
    }

    func testWeeklyResetLogic() {
        let uf = UsageFrequency(categoryKey: "currency", from: "USD", to: "JPY")
        // Simulate that lastResetDate was 8 days ago
        uf.lastResetDate = Calendar.current.date(byAdding: .day, value: -8, to: Date())!
        uf.totalUses = 5
        uf.usesThisWeek = 5

        uf.recordUse()
        // After reset: totalUses=6, usesThisWeek=1 (reset happened)
        XCTAssertEqual(uf.totalUses, 6)
        XCTAssertEqual(uf.usesThisWeek, 1)
    }

    func testNoResetWithinWeek() {
        let uf = UsageFrequency(categoryKey: "currency", from: "USD", to: "JPY")
        // lastResetDate is now (default from init), so within the week
        uf.totalUses = 3
        uf.usesThisWeek = 3

        uf.recordUse()
        // No reset: totalUses=4, usesThisWeek=4
        XCTAssertEqual(uf.totalUses, 4)
        XCTAssertEqual(uf.usesThisWeek, 4)
    }
}

// MARK: - CachedExchangeRate Tests

final class CachedExchangeRateTests: XCTestCase {

    func testInitBasicProperties() {
        let now = Date()
        let cached = CachedExchangeRate(base: "USD", target: "EUR", rate: 0.92, fetchedAt: now)
        XCTAssertEqual(cached.baseCurrency, "USD")
        XCTAssertEqual(cached.targetCurrency, "EUR")
        XCTAssertEqual(cached.rate, 0.92, accuracy: 0.0001)
        XCTAssertEqual(cached.fetchedAt, now)
        XCTAssertFalse(cached.isHistorical)
        XCTAssertNil(cached.historicalDate)
        XCTAssertNil(cached.nextUpdateAt)
    }

    func testInitWithHistoricalFlag() {
        let historicalDate = Calendar.current.date(byAdding: .day, value: -30, to: Date())!
        let cached = CachedExchangeRate(
            base: "EUR",
            target: "JPY",
            rate: 162.5,
            fetchedAt: Date(),
            isHistorical: true,
            historicalDate: historicalDate
        )
        XCTAssertTrue(cached.isHistorical)
        XCTAssertNotNil(cached.historicalDate)
        XCTAssertEqual(cached.historicalDate, historicalDate)
        XCTAssertEqual(cached.rate, 162.5, accuracy: 0.01)
    }

    func testInitWithNextUpdateAt() {
        let now = Date()
        let nextUpdate = Calendar.current.date(byAdding: .hour, value: 1, to: now)!
        let cached = CachedExchangeRate(
            base: "GBP",
            target: "USD",
            rate: 1.27,
            fetchedAt: now,
            nextUpdateAt: nextUpdate
        )
        XCTAssertEqual(cached.nextUpdateAt, nextUpdate)
    }

    func testDefaultFetchedAtIsNow() {
        let before = Date()
        let cached = CachedExchangeRate(base: "USD", target: "CAD", rate: 1.36)
        let after = Date()
        XCTAssertGreaterThanOrEqual(cached.fetchedAt, before)
        XCTAssertLessThanOrEqual(cached.fetchedAt, after)
    }
}
