import XCTest
import SwiftData
@testable import Kanverta

final class CurrencyServiceStaticTests: XCTestCase {

    // MARK: - allCurrencies

    func testAllCurrenciesIsNotEmpty() {
        // allCurrencies loads from CurrencyData.json or falls back to defaultCurrencies
        let currencies = CurrencyService.allCurrencies
        XCTAssertFalse(currencies.isEmpty, "allCurrencies should not be empty")
    }

    func testAllCurrenciesContainsUSD() {
        let currencies = CurrencyService.allCurrencies
        let usd = currencies.first(where: { $0.code == "USD" })
        XCTAssertNotNil(usd, "allCurrencies should contain USD")
        if let usd {
            XCTAssertEqual(usd.code, "USD")
            XCTAssertFalse(usd.name.isEmpty)
            XCTAssertFalse(usd.flagEmoji.isEmpty)
            XCTAssertFalse(usd.symbol.isEmpty)
        }
    }

    func testAllCurrenciesContainsEUR() {
        let currencies = CurrencyService.allCurrencies
        XCTAssertTrue(currencies.contains(where: { $0.code == "EUR" }),
                       "allCurrencies should contain EUR")
    }

    func testAllCurrenciesContainsJPY() {
        let currencies = CurrencyService.allCurrencies
        XCTAssertTrue(currencies.contains(where: { $0.code == "JPY" }),
                       "allCurrencies should contain JPY")
    }

    func testCurrencyInfoIdentifiable() {
        let info = CurrencyInfo(code: "USD", name: "US Dollar", flagEmoji: "🇺🇸", symbol: "$")
        XCTAssertEqual(info.id, "USD")
    }

    func testCurrencyInfoHashable() {
        let a = CurrencyInfo(code: "USD", name: "US Dollar", flagEmoji: "🇺🇸", symbol: "$")
        let b = CurrencyInfo(code: "USD", name: "US Dollar", flagEmoji: "🇺🇸", symbol: "$")
        XCTAssertEqual(a, b)

        var set: Set<CurrencyInfo> = []
        set.insert(a)
        set.insert(b)
        XCTAssertEqual(set.count, 1)
    }

    // MARK: - currencyRegions

    func testCurrencyRegionsNotEmpty() {
        let regions = CurrencyService.currencyRegions
        XCTAssertFalse(regions.isEmpty, "currencyRegions should not be empty")
    }

    func testCurrencyRegionsHasPopularGroup() {
        let regions = CurrencyService.currencyRegions
        let popularName = String(localized: "region.popular")
        let popular = regions.first(where: { $0.name == popularName })
        XCTAssertNotNil(popular, "currencyRegions should have a 'Popular' group")
        if let popular {
            XCTAssertFalse(popular.codes.isEmpty, "Popular group should have currency codes")
            XCTAssertTrue(popular.codes.contains("USD"), "Popular should contain USD")
            XCTAssertTrue(popular.codes.contains("EUR"), "Popular should contain EUR")
            XCTAssertTrue(popular.codes.contains("JPY"), "Popular should contain JPY")
            XCTAssertTrue(popular.codes.contains("GBP"), "Popular should contain GBP")
        }
    }

    func testCurrencyRegionGroupNamesAreUnique() {
        let regions = CurrencyService.currencyRegions
        let names = regions.map(\.name)
        XCTAssertEqual(names.count, Set(names).count, "Region group names should be unique")
    }
}

// MARK: - RateAlertService Tests

@MainActor
final class RateAlertServiceTests: XCTestCase {

    private var service: RateAlertService!
    private var modelContainer: ModelContainer!
    private var modelContext: ModelContext!

    override func setUp() {
        super.setUp()
        service = RateAlertService()
        modelContainer = try! ModelContainer(
            for: RateAlert.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        modelContext = modelContainer.mainContext
    }

    override func tearDown() {
        service = nil
        modelContext = nil
        modelContainer = nil
        super.tearDown()
    }

    // MARK: - checkAlerts: above threshold

    func testCheckAlertsTriggersAboveThreshold() {
        let alert = RateAlert(from: "USD", to: "EUR", targetRate: 0.90, direction: .above)
        let rates: [String: Double] = ["EUR": 0.95]

        let triggered = service.checkAlerts(rates: rates, alerts: [alert], context: modelContext)

        XCTAssertEqual(triggered.count, 1)
        XCTAssertTrue(alert.wasTriggered)
        XCTAssertNotNil(alert.triggeredAt)
    }

    func testCheckAlertsTriggersAboveExactMatch() {
        let alert = RateAlert(from: "USD", to: "EUR", targetRate: 0.90, direction: .above)
        let rates: [String: Double] = ["EUR": 0.90]

        let triggered = service.checkAlerts(rates: rates, alerts: [alert], context: modelContext)

        XCTAssertEqual(triggered.count, 1, "Alert should trigger when rate equals target (>=)")
        XCTAssertTrue(alert.wasTriggered)
    }

    func testCheckAlertsDoesNotTriggerAboveWhenBelow() {
        let alert = RateAlert(from: "USD", to: "EUR", targetRate: 0.90, direction: .above)
        let rates: [String: Double] = ["EUR": 0.85]

        let triggered = service.checkAlerts(rates: rates, alerts: [alert], context: modelContext)

        XCTAssertEqual(triggered.count, 0)
        XCTAssertFalse(alert.wasTriggered)
        XCTAssertNil(alert.triggeredAt)
    }

    // MARK: - checkAlerts: below threshold

    func testCheckAlertsTriggersBelowThreshold() {
        let alert = RateAlert(from: "USD", to: "JPY", targetRate: 145.0, direction: .below)
        let rates: [String: Double] = ["JPY": 140.0]

        let triggered = service.checkAlerts(rates: rates, alerts: [alert], context: modelContext)

        XCTAssertEqual(triggered.count, 1)
        XCTAssertTrue(alert.wasTriggered)
        XCTAssertNotNil(alert.triggeredAt)
    }

    func testCheckAlertsTriggersBelowExactMatch() {
        let alert = RateAlert(from: "USD", to: "JPY", targetRate: 145.0, direction: .below)
        let rates: [String: Double] = ["JPY": 145.0]

        let triggered = service.checkAlerts(rates: rates, alerts: [alert], context: modelContext)

        XCTAssertEqual(triggered.count, 1, "Alert should trigger when rate equals target (<=)")
    }

    func testCheckAlertsDoesNotTriggerBelowWhenAbove() {
        let alert = RateAlert(from: "USD", to: "JPY", targetRate: 145.0, direction: .below)
        let rates: [String: Double] = ["JPY": 150.0]

        let triggered = service.checkAlerts(rates: rates, alerts: [alert], context: modelContext)

        XCTAssertEqual(triggered.count, 0)
        XCTAssertFalse(alert.wasTriggered)
    }

    // MARK: - checkAlerts: inactive / already triggered

    func testCheckAlertsSkipsInactiveAlert() {
        let alert = RateAlert(from: "USD", to: "EUR", targetRate: 0.90, direction: .above)
        alert.isActive = false
        let rates: [String: Double] = ["EUR": 0.95]

        let triggered = service.checkAlerts(rates: rates, alerts: [alert], context: modelContext)

        XCTAssertEqual(triggered.count, 0, "Inactive alert should not trigger")
        XCTAssertFalse(alert.wasTriggered)
    }

    func testCheckAlertsSkipsAlreadyTriggeredAlert() {
        let alert = RateAlert(from: "USD", to: "EUR", targetRate: 0.90, direction: .above)
        alert.wasTriggered = true
        alert.triggeredAt = Date()
        let rates: [String: Double] = ["EUR": 0.95]

        let triggered = service.checkAlerts(rates: rates, alerts: [alert], context: modelContext)

        XCTAssertEqual(triggered.count, 0, "Already triggered alert should not re-trigger")
    }

    // MARK: - checkAlerts: missing rate

    func testCheckAlertsSkipsWhenRateMissing() {
        let alert = RateAlert(from: "USD", to: "EUR", targetRate: 0.90, direction: .above)
        let rates: [String: Double] = ["JPY": 150.0] // EUR not in rates

        let triggered = service.checkAlerts(rates: rates, alerts: [alert], context: modelContext)

        XCTAssertEqual(triggered.count, 0, "Should skip when target currency not in rates")
        XCTAssertFalse(alert.wasTriggered)
    }

    // MARK: - checkAlerts: multiple alerts

    func testCheckAlertsMultipleAlerts() {
        let alert1 = RateAlert(from: "USD", to: "EUR", targetRate: 0.90, direction: .above)
        let alert2 = RateAlert(from: "USD", to: "JPY", targetRate: 145.0, direction: .below)
        let alert3 = RateAlert(from: "USD", to: "GBP", targetRate: 0.70, direction: .above)

        let rates: [String: Double] = [
            "EUR": 0.95,  // triggers alert1 (above 0.90)
            "JPY": 150.0, // doesn't trigger alert2 (not below 145)
            "GBP": 0.65,  // doesn't trigger alert3 (not above 0.70)
        ]

        let triggered = service.checkAlerts(rates: rates, alerts: [alert1, alert2, alert3], context: modelContext)

        XCTAssertEqual(triggered.count, 1)
        XCTAssertTrue(alert1.wasTriggered)
        XCTAssertFalse(alert2.wasTriggered)
        XCTAssertFalse(alert3.wasTriggered)
    }

    func testCheckAlertsEmptyAlerts() {
        let rates: [String: Double] = ["EUR": 0.95]
        let triggered = service.checkAlerts(rates: rates, alerts: [], context: modelContext)
        XCTAssertEqual(triggered.count, 0)
    }

    func testCheckAlertsEmptyRates() {
        let alert = RateAlert(from: "USD", to: "EUR", targetRate: 0.90, direction: .above)
        let triggered = service.checkAlerts(rates: [:], alerts: [alert], context: modelContext)
        XCTAssertEqual(triggered.count, 0)
    }
}
