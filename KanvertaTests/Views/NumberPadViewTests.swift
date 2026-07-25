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
        let rows = NumberPadView.keyLayout(showsOperators: false)
        let allKeys = rows.flatMap { $0 }

        XCTAssertEqual(allKeys.count, 12, "デフォルトのキーパッドは元の12キーのままであるべき")
        XCTAssertFalse(
            allKeys.contains { if case .op = $0 { return true } else { return false } },
            "デフォルトのキーパッドに演算子キーが含まれてはいけない"
        )
    }

    /// 換算画面が `showsOperators: true` を渡したときは、4演算子すべてを
    /// 含む16キー(4列×4行)のレイアウトになる。
    func testShowsOperatorsAddsAllFourOperators() {
        let rows = NumberPadView.keyLayout(showsOperators: true)
        let allKeys = rows.flatMap { $0 }

        XCTAssertEqual(allKeys.count, 16, "演算子ありのキーパッドは16キー(4列×4行)であるべき")
        for op: Operator in [.add, .subtract, .multiply, .divide] {
            XCTAssertTrue(allKeys.contains(.op(op)), "\(op) キーが見つからない")
        }
    }

    /// 上の2つは `keyLayout(showsOperators:)` を引数明示で呼ぶだけなので、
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
