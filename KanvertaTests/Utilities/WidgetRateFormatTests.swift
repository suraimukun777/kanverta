import XCTest
@testable import Kanverta

final class WidgetRateFormatTests: XCTestCase {
    func testRateFromOneShowsTwoDecimals() {
        XCTAssertEqual(WidgetRateFormat.format(159.5414), "159.54")
    }

    /// 1 未満のレートを小数2桁で丸めると 0.0063 が「0.01」になっていた。
    func testSmallRateKeepsSignificantDigits() {
        XCTAssertEqual(WidgetRateFormat.format(0.006268), "0.006268")
        XCTAssertEqual(WidgetRateFormat.format(0.9123), "0.9123")
    }
}
