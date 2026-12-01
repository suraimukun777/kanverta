import XCTest
@testable import Kanverta

/// ウィジェットが自分でレートを取りに行くための部品。
final class WidgetRateRefresherTests: XCTestCase {
    func testParsesExchangeRateAPIResponse() {
        let json = #"{"result":"success","base_code":"USD","rates":{"USD":1,"JPY":155.42}}"#
        XCTAssertEqual(WidgetRateRefresher.parseRate(from: Data(json.utf8), to: "JPY"), 155.42)
    }

    func testParsesFrankfurterResponse() {
        let json = #"{"amount":1.0,"base":"EUR","date":"2026-11-30","rates":{"JPY":170.1}}"#
        XCTAssertEqual(WidgetRateRefresher.parseRate(from: Data(json.utf8), to: "JPY"), 170.1)
    }

    func testMissingCurrencyOrBadDataGivesNil() {
        let json = #"{"result":"success","rates":{"EUR":0.9}}"#
        XCTAssertNil(WidgetRateRefresher.parseRate(from: Data(json.utf8), to: "JPY"))
        XCTAssertNil(WidgetRateRefresher.parseRate(from: Data("oops".utf8), to: "JPY"))
        XCTAssertNil(WidgetRateRefresher.parseRate(from: Data(#"{"result":"error","rates":{"JPY":1}}"#.utf8), to: "JPY"))
    }

    func testZeroOrNegativeRateGivesNil() {
        XCTAssertNil(WidgetRateRefresher.parseRate(from: Data(#"{"rates":{"JPY":0}}"#.utf8), to: "JPY"))
    }

    func testStaleAfterAnHour() {
        let now = Date(timeIntervalSince1970: 100_000)
        XCTAssertTrue(WidgetRateRefresher.isStale(lastUpdated: nil, now: now))
        XCTAssertTrue(WidgetRateRefresher.isStale(lastUpdated: now.addingTimeInterval(-3601), now: now))
        XCTAssertFalse(WidgetRateRefresher.isStale(lastUpdated: now.addingTimeInterval(-60), now: now))
    }
}
