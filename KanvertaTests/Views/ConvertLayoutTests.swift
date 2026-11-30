import XCTest
import SwiftUI
@testable import Kanverta

/// iPad（横幅が広いとき）は換算画面を中央にまとめ、全体を大きくする。
/// iPhone と iPad の分割表示（横幅が狭いとき）は今のまま。
final class ConvertLayoutTests: XCTestCase {

    func testCompactWidthKeepsIPhoneLayout() {
        let layout = ConvertLayout(isRegularWidth: false)
        XCTAssertEqual(layout.scale, 1)
        XCTAssertNil(layout.maxContentWidth, "iPhone は横幅いっぱいを使う")
        XCTAssertEqual(layout.amountFontSize, 56)
        XCTAssertNil(layout.minimumTypeSize)
    }

    func testRegularWidthCentersAndEnlarges() {
        let layout = ConvertLayout(isRegularWidth: true)
        XCTAssertGreaterThan(layout.scale, 1)
        XCTAssertEqual(layout.maxContentWidth, 640)
        XCTAssertGreaterThan(layout.amountFontSize, 56)
        XCTAssertEqual(layout.minimumTypeSize, .xxLarge)
    }

    /// 文字サイズは「最低これだけ」。利用者がもっと大きくしていればそちらを使う。
    func testTypeSizeNeverShrinksUsersChoice() {
        let layout = ConvertLayout(isRegularWidth: true)
        XCTAssertEqual(layout.typeSize(for: .medium), .xxLarge)
        XCTAssertEqual(layout.typeSize(for: .accessibility2), .accessibility2)
        XCTAssertEqual(ConvertLayout(isRegularWidth: false).typeSize(for: .small), .small)
    }
}
