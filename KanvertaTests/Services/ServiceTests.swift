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
