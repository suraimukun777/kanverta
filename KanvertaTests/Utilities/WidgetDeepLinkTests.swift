import XCTest
@testable import Kanverta

/// ウィジェットをタップしたときに、その通貨ペアの換算画面を開くリンク。
final class WidgetDeepLinkTests: XCTestCase {
    func testURLRoundTripsPair() {
        let url = WidgetDeepLink.url(from: "USD", to: "JPY")
        XCTAssertEqual(url.absoluteString, "kanverta://convert?from=USD&to=JPY")
        let pair = WidgetDeepLink.pair(from: url)
        XCTAssertEqual(pair?.from, "USD")
        XCTAssertEqual(pair?.to, "JPY")
    }

    func testOtherSchemeOrHostIsIgnored() {
        XCTAssertNil(WidgetDeepLink.pair(from: URL(string: "https://convert?from=USD&to=JPY")!))
        XCTAssertNil(WidgetDeepLink.pair(from: URL(string: "kanverta://settings?from=USD&to=JPY")!))
    }

    func testMissingOrMalformedCodeIsIgnored() {
        XCTAssertNil(WidgetDeepLink.pair(from: URL(string: "kanverta://convert?from=USD")!))
        XCTAssertNil(WidgetDeepLink.pair(from: URL(string: "kanverta://convert?from=USD&to=jp")!))
        XCTAssertNil(WidgetDeepLink.pair(from: URL(string: "kanverta://convert?from=USD&to=TOOLONGCODE")!))
    }

    func testSamePairIsIgnored() {
        XCTAssertNil(WidgetDeepLink.pair(from: URL(string: "kanverta://convert?from=USD&to=USD")!))
    }
}
