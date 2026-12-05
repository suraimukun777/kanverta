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

/// 大きい画面ではテンキーを空いた高さに合わせて大きくする（上限あり）。
/// `availableHeight` は換算画面の高さで、広告バナーの分はすでに除かれている
/// （広告除去後は 50pt 高くなる）。`contentHeight` はテンキーより上の内容の高さ。
final class NumberPadFittedHeightTests: XCTestCase {
    private let base = AppConstants.Layout.numberPadButtonHeight
    private let maxHeight = AppConstants.Layout.numberPadMaxButtonHeight
    private let spacing = AppConstants.Layout.numberPadRowSpacing

    private func fitted(_ available: CGFloat, _ content: CGFloat) -> CGFloat {
        NumberPadView.fittedButtonHeight(availableHeight: available, contentHeight: content)
    }

    /// iPhone SE（タブバー・広告あり、約495pt）は高さが足りないので、キーを少し低くする。
    func testSEWithTabBarShrinksKeysButNotBelowFloor() {
        let h = fitted(495, 230)
        XCTAssertLessThan(h, base)
        XCTAssertGreaterThanOrEqual(h, AppConstants.Layout.numberPadMinButtonHeight)
    }

    /// どれだけ足りなくても、下限より低くはしない。
    func testKeysNeverGoBelowFloor() {
        XCTAssertEqual(fitted(400, 300), AppConstants.Layout.numberPadMinButtonHeight)
    }

    /// 下限の高さでも、右の列（÷ × − + =）のキーは 40pt 以上。
    func testKeyFloorKeepsOperatorKeysAtLeast40() {
        let opH = NumberPadView.operatorKeyHeight(buttonHeight: AppConstants.Layout.numberPadMinButtonHeight)
        XCTAssertGreaterThanOrEqual(opH, 40)
    }

    /// 内容の高さがまだ測れていない（0）ときは基本の高さ。
    func testUnmeasuredContentKeepsBaseHeight() {
        XCTAssertEqual(fitted(745, 0), base)
    }

    /// 16 Pro Max（広告あり）は余りを使って大きくなる。
    func testTallScreenGrowsKeys() {
        let h = fitted(745, 350)
        XCTAssertGreaterThan(h, base)
        XCTAssertLessThanOrEqual(h, maxHeight)
    }

    /// 大きくしても、内容・テンキー・ゆとりが画面に収まる（はみ出さない）。
    func testGrownKeypadStillFits() {
        for available in stride(from: 600.0, through: 1000.0, by: 25.0) {
            let h = fitted(available, 350)
            guard h > base else { continue }
            let keypad = 4 * h + 3 * spacing
            XCTAssertLessThanOrEqual(350 + keypad + AppConstants.Layout.numberPadBreathingRoom, available,
                                     "available \(available)")
        }
    }

    /// 広告除去で高さが増えると、キーもそれ以上に小さくはならない。
    func testAdFreeIsAtLeastAsTallAsWithAds() {
        XCTAssertGreaterThanOrEqual(fitted(795, 350), fitted(745, 350))
    }

    /// iPad などではいくら高くても上限で止まる。
    func testVeryTallScreenIsCapped() {
        XCTAssertEqual(fitted(1300, 350), maxHeight)
    }
}
