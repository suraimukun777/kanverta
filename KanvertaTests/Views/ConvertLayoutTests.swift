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

    /// βフィードバック（ビルド31、iPhone 14・広告あり＝高さ約658pt）: 詰めた
    /// 配置で2枚のカードがくっついて（-4pt）窮屈だった。隙間を残す。
    func testCompactCardsKeepAVisibleGap() {
        XCTAssertEqual(ConvertLayout.cardStackDensity(availableHeight: 658), .compact)
        XCTAssertGreaterThanOrEqual(ConvertLayout.cardGap(.compact), 8)
    }

    /// iPhone SE（広告あり、約553pt）は余裕が10ptほどしかなく、隙間を足すと
    /// レート行がテンキーの下に隠れた。カードは重ならない程度にとどめる。
    func testTightCardsMeetWithoutOverlapping() {
        XCTAssertEqual(ConvertLayout.cardStackDensity(availableHeight: 553), .tight)
        XCTAssertGreaterThanOrEqual(ConvertLayout.cardGap(.tight), 0)
        XCTAssertLessThanOrEqual(ConvertLayout.cardGap(.tight), 4)
    }

    /// 高い画面では⇆ボタンが自分の段を持つ。
    func testTallScreensUseTheRegularStack() {
        XCTAssertEqual(ConvertLayout.cardStackDensity(availableHeight: 745), .regular)
    }

    /// 低い画面ほど、カードの段は低くなる。
    func testDenserStacksAreShorter() {
        XCTAssertLessThan(ConvertLayout.cardGap(.tight), ConvertLayout.cardGap(.compact))
        XCTAssertLessThan(ConvertLayout.cardGap(.compact), ConvertLayout.cardGap(.regular))
    }

    /// 詰めた配置でも⇆ボタンは2枚のカードにまたがる（隙間より大きい）。
    func testStraddlingSwapButtonIsTallerThanTheGap() {
        XCTAssertGreaterThan(AppConstants.Layout.swapButtonSize, ConvertLayout.cardGap(.compact))
        XCTAssertGreaterThan(AppConstants.Layout.swapButtonSize, ConvertLayout.cardGap(.tight))
    }

    /// 同じフィードバック: レート行とテンキーの間が空きすぎていた。
    func testBreathingRoomAboveKeypadIsModest() {
        XCTAssertLessThanOrEqual(AppConstants.Layout.numberPadBreathingRoom, 12)
    }

    /// タブバーを戻したあとの実測（2026-12-05）。SE は広告あり 495pt・なし 554pt、
    /// iPhone 16 は広告あり 610pt・なし 671pt。
    func testMeasuredHeightsWithTabBar() {
        XCTAssertEqual(ConvertLayout.cardStackDensity(availableHeight: 495), .tight)
        XCTAssertEqual(ConvertLayout.cardStackDensity(availableHeight: 554), .tight)
        XCTAssertEqual(ConvertLayout.cardStackDensity(availableHeight: 610), .compact)
        XCTAssertEqual(ConvertLayout.cardStackDensity(availableHeight: 671), .compact)
    }

    /// SE（.tight）は金額の文字を小さくして、要素を隠さずに収める。
    func testTightDensityUsesSmallerAmountFont() {
        let phone = ConvertLayout(isRegularWidth: false)
        XCTAssertEqual(phone.amountFontSize(for: .tight), 44)
        XCTAssertEqual(phone.amountFontSize(for: .compact), 56)
        XCTAssertEqual(phone.amountFontSize(for: .regular), 56)
        XCTAssertEqual(ConvertLayout(isRegularWidth: true).amountFontSize(for: .regular), 84)
    }

    /// 金額を小さくしても SE（広告あり）では「◯分前 更新」の行がテンキーに隠れた。
    /// .tight だけカードの上下の余白も詰める。
    func testTightDensityTightensCardPadding() {
        XCTAssertLessThan(ConvertLayout.cardVerticalPadding(.tight), ConvertLayout.cardVerticalPadding(.compact))
        XCTAssertEqual(ConvertLayout.cardVerticalPadding(.compact), 12)
        XCTAssertEqual(ConvertLayout.cardVerticalPadding(.regular), 12)
    }

    /// 換算タブのアイコンは iOS 18 の記号名。iOS 17 では無いので、昔からある記号に替える。
    func testConvertTabSymbolFallsBackWhenUnavailable() {
        XCTAssertEqual(ConvertLayout.convertSymbolName { _ in true },
                       "coloncurrencysign.arrow.trianglehead.counterclockwise.rotate.90")
        XCTAssertEqual(ConvertLayout.convertSymbolName { _ in false }, "dollarsign.arrow.circlepath")
    }
}
