import XCTest
@testable import Kanverta

/// `NumberPadView` の鍵配列(`keys`)は本来 private なビューの内部データだが、
/// `showsOperators` によるレイアウト切り替えは見た目のテストが難しい。
/// そこで `NumberPadView.keyLayout(showsOperators:)` を internal な static func
/// として切り出し、ビュー全体をテスト可能にすることなくこの1点だけを
/// テストから到達可能にしている。
final class NumberPadViewTests: XCTestCase {

    /// コミット 367299f でテンキーに演算子キーが追加された際の回帰テスト。
    /// トラベル画面（`TipCalculatorView` 等）は素の `@State` 文字列に束縛し
    /// `Double(text) ?? 0` でパースするだけなので、演算子文字が1文字でも
    /// 混じると変換結果が無言で0になってしまう。換算画面以外の全呼び出し元は
    /// 元の12キー・演算子なしレイアウトのままでなければならない。
    func testDefaultKeypadHasOriginalTwelveKeysAndNoOperators() {
        let layout = NumberPadView.keyLayout(showsOperators: false)
        XCTAssertEqual(layout.digitRows.flatMap { $0 }.count, 12,
                       "デフォルトのキーパッドは元の12キーのままであるべき")
        XCTAssertTrue(layout.operatorColumn.isEmpty, "トラベル画面に演算子や = を出してはいけない")
    }

    /// 換算画面の右端の列は ÷ × − + = の5キー（上から）。
    func testOperatorColumnIsDivideMultiplySubtractAddEquals() {
        let layout = NumberPadView.keyLayout(showsOperators: true)
        XCTAssertEqual(layout.operatorColumn,
                       [.op(.divide), .op(.multiply), .op(.subtract), .op(.add), .equals])
    }

    func testDigitRowsAreUnchangedWhenOperatorsAreShown() {
        XCTAssertEqual(NumberPadView.keyLayout(showsOperators: true).digitRows,
                       NumberPadView.keyLayout(showsOperators: false).digitRows,
                       "数字の 3×4 は演算子の有無で変えない")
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

    /// 上のテストは `keyLayout(showsOperators:)` を引数明示で呼ぶだけなので、
    /// **既定値そのもの**は検証していない。トラベル4画面を演算子から守って
    /// いるのはその既定値なので、ここが変わると高速スイートを素通りしたまま
    /// 無言の0バグが復活する。既定値を直接固定する。
    func testShowsOperatorsDefaultsToFalse() {
        let pad = NumberPadView(text: .constant(""))
        XCTAssertFalse(
            pad.showsOperators,
            "既定で演算子を出してはいけない。トラベル画面は Double(text) ?? 0 で読むだけなので、演算子が混じると結果が無言で0になる"
        )
    }
}
