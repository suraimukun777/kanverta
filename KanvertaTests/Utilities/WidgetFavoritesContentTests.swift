import XCTest
@testable import Kanverta

/// お気に入りウィジェットに出す行。ウィジェットの拡張はテストから
/// 直接呼べないので、行の作り方は Shared に置いてここで確かめる。
final class WidgetFavoritesContentTests: XCTestCase {

    private func fav(_ from: String, _ to: String, _ rate: Double?) -> SharedFavorite {
        SharedFavorite(id: UUID(), fromCurrency: from, toCurrency: to, rate: rate)
    }

    func testRowsShowRateForEachFavorite() {
        let rows = WidgetFavoritesContent.rows(for: [fav("USD", "JPY", 159.5414)])
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0].from, "USD")
        XCTAssertEqual(rows[0].to, "JPY")
        XCTAssertEqual(rows[0].value, "159.54")
    }

    /// 1 未満のレートを小数2桁で丸めると 0.0063 が「0.01」になっていた。
    func testSmallRateKeepsSignificantDigits() {
        XCTAssertEqual(WidgetFavoritesContent.formatRate(0.006268), "0.006268")
        XCTAssertEqual(WidgetFavoritesContent.formatRate(0.9123), "0.9123")
    }

    func testMissingRateShowsDashes() {
        XCTAssertEqual(WidgetFavoritesContent.rows(for: [fav("USD", "JPY", nil)])[0].value, "--")
    }

    /// お気に入りが無いときは見本データ（固定の 152.00 円や km/kg/°C）を出さず、
    /// 行を空にして案内を出す。
    func testNoFavoritesGivesNoRows() {
        XCTAssertTrue(WidgetFavoritesContent.rows(for: []).isEmpty)
    }
}
