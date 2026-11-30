import XCTest
@testable import Kanverta

/// テンキーの並びは見た目のテストが難しいので、`NumberPadView.keyLayout()` を
/// internal な static func として切り出し、この1点だけをテストから確かめる。
final class NumberPadViewTests: XCTestCase {

    /// 数字の 3×4（1〜9、小数点、0、⌫）。
    func testKeypadHasTwelveDigitKeys() {
        XCTAssertEqual(NumberPadView.keyLayout().digitRows.flatMap { $0 }.count, 12)
    }

    /// 右端の列は ÷ × − + = の5キー（上から）。
    func testOperatorColumnIsDivideMultiplySubtractAddEquals() {
        XCTAssertEqual(NumberPadView.keyLayout().operatorColumn,
                       [.op(.divide), .op(.multiply), .op(.subtract), .op(.add), .equals])
    }

    /// 右の列の5キーは、左の数字4段と同じ高さに収める（テンキー全体を高くしない）。
    func testOperatorKeyHeightKeepsTheKeypadHeight() {
        let h = AppConstants.Layout.numberPadButtonHeight
        let opH = NumberPadView.operatorKeyHeight(buttonHeight: h)
        XCTAssertEqual(opH * 5 + AppConstants.Layout.operatorColumnSpacing * 4,
                       h * 4 + AppConstants.Layout.numberPadRowSpacing * 3, accuracy: 0.001,
                       "右の列は左の4段と同じ高さに収める")
        XCTAssertGreaterThanOrEqual(opH, 44, "Apple の押しやすさの目安")
    }
}
