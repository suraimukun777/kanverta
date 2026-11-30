import XCTest
@testable import Kanverta

final class FormulaInputRulesTests: XCTestCase {

    // MARK: - 数字と小数点

    func testDigitsAppend() {
        XCTAssertEqual(FormulaInputRules.apply(.digit("1"), to: ""), "1")
        XCTAssertEqual(FormulaInputRules.apply(.digit("2"), to: "1"), "12")
    }

    func testLeadingDecimalInsertsZero() {
        XCTAssertEqual(FormulaInputRules.apply(.decimal, to: ""), "0.")
    }

    func testSecondDecimalInSameNumberIsIgnored() {
        XCTAssertEqual(FormulaInputRules.apply(.decimal, to: "1.5"), "1.5")
    }

    /// 小数点は「数値ごとに1つ」。1.5+2 の 2 には打てる。
    func testDecimalAllowedInSecondNumber() {
        XCTAssertEqual(FormulaInputRules.apply(.decimal, to: "1.5+2"), "1.5+2.")
    }

    func testDecimalAfterOperatorInsertsZero() {
        XCTAssertEqual(FormulaInputRules.apply(.decimal, to: "120+"), "120+0.")
    }

    // MARK: - 演算子

    func testLeadingOperatorIsIgnored() {
        XCTAssertEqual(FormulaInputRules.apply(.op(.add), to: ""), "")
    }

    func testOperatorAppends() {
        XCTAssertEqual(FormulaInputRules.apply(.op(.add), to: "120"), "120+")
    }

    /// 打ち間違いの訂正が自然にできるよう、演算子の直後の演算子は置換する。
    func testConsecutiveOperatorReplaces() {
        XCTAssertEqual(FormulaInputRules.apply(.op(.multiply), to: "120+"), "120*")
    }

    /// "1." のまま演算子を打たれたら、末尾の "." を0で埋めて "1.0+" にしていた
    /// (旧実装)。だがこれは数値としては "1." と同じものに1文字を無条件で
    /// 追加する操作で、単一金額の15文字上限をちょうど跨ぐ瞬間にセグメントを
    /// 実質1文字広げてしまう。広がった直後にバックスペースで演算子だけを
    /// 消すと、15文字上限より長い単一金額が残り isValidExpression に拒否され、
    /// しかもそれ以上バックスペースを押しても同じ文字列に戻り続けて
    /// 抜け出せなくなる（詳細は下記 "契約の完全化" セクションのテスト参照）。
    /// "." を0で埋めるのではなく落とすことで、"1." と "1" が同じ数値である
    /// ことをそのまま活かし、文字列は広がらず縮む。見た目としても自然になる。
    func testOperatorAfterTrailingDecimalDropsDotInsteadOfPaddingZero() {
        XCTAssertEqual(FormulaInputRules.apply(.op(.add), to: "1."), "1+")
    }

    /// 先頭の "0." (空欄に小数点を打った結果) でも同様に "." を落とす。
    func testOperatorAfterLeadingZeroDecimalDropsDot() {
        XCTAssertEqual(FormulaInputRules.apply(.op(.add), to: "0."), "0+")
    }

    // MARK: - 削除

    func testBackspaceRemovesLastCharacter() {
        XCTAssertEqual(FormulaInputRules.apply(.backspace, to: "120+"), "120")
    }

    func testBackspaceOnEmptyIsNoOp() {
        XCTAssertEqual(FormulaInputRules.apply(.backspace, to: ""), "")
    }

    // MARK: - containsOperator

    func testContainsOperator() {
        XCTAssertFalse(FormulaInputRules.containsOperator("1234.5"))
        XCTAssertTrue(FormulaInputRules.containsOperator("120+35"))
        XCTAssertTrue(FormulaInputRules.containsOperator("12*3"))
    }

    // MARK: - numberSegments

    func testNumberSegments() {
        XCTAssertEqual(FormulaInputRules.numberSegments(of: "120+35*2"), ["120", "35", "2"])
        XCTAssertEqual(FormulaInputRules.numberSegments(of: "120+"), ["120", ""])
        XCTAssertEqual(FormulaInputRules.numberSegments(of: "5"), ["5"])
    }

    // MARK: - isValidExpression

    func testPlainNumberIsValid() {
        XCTAssertTrue(FormulaInputRules.isValidExpression("1234.5"))
    }

    /// 現行の isValidInput は「文字列全体で小数点1つまで」なのでこれを弾く。
    /// 数値ごとの判定に変わったことを固定する。
    func testTwoDecimalsInDifferentNumbersIsValid() {
        XCTAssertTrue(FormulaInputRules.isValidExpression("1.5+2.5"))
    }

    func testTrailingOperatorIsValidBecauseItIsUnfinished() {
        XCTAssertTrue(FormulaInputRules.isValidExpression("120+"))
    }

    func testEmptyIsValid() {
        XCTAssertTrue(FormulaInputRules.isValidExpression(""))
    }

    func testTwoDecimalsInSameNumberIsInvalid() {
        XCTAssertFalse(FormulaInputRules.isValidExpression("1.5.5"))
    }

    func testConsecutiveOperatorsAreInvalid() {
        XCTAssertFalse(FormulaInputRules.isValidExpression("120+*35"))
    }

    func testLeadingOperatorIsInvalid() {
        XCTAssertFalse(FormulaInputRules.isValidExpression("+120"))
    }

    func testLettersAreInvalid() {
        XCTAssertFalse(FormulaInputRules.isValidExpression("120EUR"))
    }

    /// 演算子を含む式には `Limits.maxInputLength`(15) ではなく
    /// `FormulaParser.maxInputLength`(500) を適用する。18文字の3口の式が
    /// この機能の主目的（ホテル代+電車代+夕食代）そのものなので、単一金額用の
    /// 制限で弾かれてはいけない。
    func testExpressionWithOperatorsOverPlainLimitIsValid() {
        XCTAssertTrue(FormulaInputRules.isValidExpression("120.50+35.25+48.75"))
    }

    /// 演算子を含まない単一金額は引き続き `Limits.maxInputLength`(15) で弾く。
    func testPlainNumberOverLimitIsInvalid() {
        XCTAssertFalse(FormulaInputRules.isValidExpression("1234567890123456"))
    }

    func testExpressionAtFormulaParserLimitIsValid() {
        let expression = String(repeating: "1+", count: 250)
        XCTAssertEqual(expression.count, AppConstants.FormulaParser.maxInputLength)
        XCTAssertTrue(FormulaInputRules.isValidExpression(expression))
    }

    func testExpressionOverFormulaParserLimitIsInvalid() {
        let expression = String(repeating: "1+", count: 250) + "1"
        XCTAssertEqual(expression.count, AppConstants.FormulaParser.maxInputLength + 1)
        XCTAssertFalse(FormulaInputRules.isValidExpression(expression))
    }

    /// `Character.isNumber` は全角数字も true を返すが、テンキーからは入力できず
    /// `Double()` にも通らないので弾く。以前の `isValidInput` の ASCII 限定の
    /// 挙動を踏襲する。
    func testFullWidthDigitIsInvalid() {
        XCTAssertFalse(FormulaInputRules.isValidExpression("１２３"))
    }

    /// `Character.isNumber` は分数記号(½)も true を返すが、同様の理由で弾く。
    func testFractionCharacterIsInvalid() {
        XCTAssertFalse(FormulaInputRules.isValidExpression("½"))
    }

    // MARK: - 契約とセグメント長 (apply は isValidExpression が拒否する文字列を作らない)

    /// 単一金額が15文字上限に達している状態で数字を打っても、桁上限超えの
    /// 候補は isValidExpression に拒否されるので元の文字列のまま。
    func testApplyDigitAtPlainLimitReturnsUnchanged() {
        let atLimit = String(repeating: "1", count: AppConstants.Limits.maxInputLength)
        XCTAssertEqual(atLimit.count, AppConstants.Limits.maxInputLength)
        XCTAssertEqual(FormulaInputRules.apply(.digit("2"), to: atLimit), atLimit)
    }

    /// 式の中の1セグメントが桁上限(18)に達している状態で数字を打っても、
    /// セグメント桁数チェックに拒否されるので元の文字列のまま。全体は500文字
    /// 未満なので、これは新しいセグメント単位のチェックがなければ通ってしまう。
    func testApplyDigitAtSegmentDigitLimitReturnsUnchanged() {
        let atLimit = "1+" + String(repeating: "9", count: AppConstants.FormulaParser.maxNumberDigits)
        XCTAssertEqual(FormulaInputRules.apply(.digit("9"), to: atLimit), atLimit)
    }

    /// backspace はどんな上限を超えていても常に機能する。半角文字以外の経路
    /// (OCR等)で上限超えの文字列が来ても、ユーザーは常に削除で抜け出せる。
    func testBackspaceWorksEvenOverAnyLimit() {
        let overLimit = String(repeating: "1", count: AppConstants.FormulaParser.maxInputLength + 50)
        XCTAssertEqual(FormulaInputRules.apply(.backspace, to: overLimit), String(overLimit.dropLast()))
    }

    /// maxNumberDigits(18) を超える桁数の単一数値は無効。
    /// 注記: 演算子なしの単一金額は15文字上限が18桁より先に効くため、この
    /// テストは新しいセグメント桁数チェックそのものより外側の桁数上限を
    /// 固定するテストになる（単一金額ではセグメント桁数チェックに到達しない）。
    func testSingleNumberOverDigitLimitIsInvalid() {
        let number = String(repeating: "9", count: AppConstants.FormulaParser.maxNumberDigits + 1)
        XCTAssertFalse(FormulaInputRules.isValidExpression(number))
    }

    /// 式全体は500文字未満でも、最初のセグメントが桁上限(18)を超えていれば無効。
    /// Tokenizer の maxNumberDigits チェックに到達する前に、キーパッド側で
    /// 弾かれるべきケース。
    func testExpressionWithFirstSegmentOverDigitLimitIsInvalid() {
        let firstSegment = String(repeating: "9", count: AppConstants.FormulaParser.maxNumberDigits + 1)
        let expression = firstSegment + "+1"
        XCTAssertLessThan(expression.count, AppConstants.FormulaParser.maxInputLength)
        XCTAssertFalse(FormulaInputRules.isValidExpression(expression))
    }

    /// セグメント桁数チェックを追加しても、通常の3口の式（ホテル代+電車代+
    /// 夕食代のような想定ケース）は引き続き有効。厳しくしすぎていないかの
    /// 歯止め。
    func testNormalExpressionWithDecimalsIsStillValid() {
        XCTAssertTrue(FormulaInputRules.isValidExpression("120.50+35.25+48.75"))
    }

    // MARK: - 末尾小数点の扱いと契約の完全化

    /// レビュアーが辿った17打鍵の再現: 14桁 (15文字上限の1つ手前) + "." で
    /// ちょうど15文字上限に到達 → "+" で式モード(500文字上限)に切り替わり
    /// セグメントが実質16文字相当に広がる (旧実装の "1.0+" 方式) → バック
    /// スペースで "+" だけを消すと16文字の単一金額が残り、単一金額の15文字
    /// 上限に照らして無効になる、という罠を固定する。
    func testBackspaceAfterOperatorAtPlainLimitBoundaryStaysValid() {
        var text = ""
        for digit in "12345678901234" {
            text = FormulaInputRules.apply(.digit(String(digit)), to: text)
        }
        text = FormulaInputRules.apply(.decimal, to: text)
        text = FormulaInputRules.apply(.op(.add), to: text)
        text = FormulaInputRules.apply(.backspace, to: text)

        XCTAssertTrue(FormulaInputRules.isValidExpression(text))
    }

    /// 上と同じシーケンスを1手ごとに検証する。数字・小数点・演算子の適用は
    /// applyIfValid が無効な候補を弾いて元の文字列を返す仕組みそのものにより
    /// 構造的に無効化できない。この性質が実際に効くのは最後のバックスペース
    /// だけ — バックスペースだけが無条件 (isValidExpression を経由しない) な
    /// ので、契約が本当に試されるのはそこ一手のみである。
    func testEachStepOfBoundaryCrossingSequenceStaysValid() {
        var keys: [NumberKey] = "12345678901234".map { .digit(String($0)) }
        keys.append(.decimal)
        keys.append(.op(.add))
        keys.append(.backspace)

        var text = ""
        for key in keys {
            text = FormulaInputRules.apply(key, to: text)
            XCTAssertTrue(FormulaInputRules.isValidExpression(text), "invalid after applying \(key): \"\(text)\"")
        }
    }

    /// レビュアーが辿ったのは1事例に過ぎない。キーパッドで到達しうる
    /// 「演算子なしの単一金額」の形 — 桁数と小数点の位置の組み合わせ全体
    /// (15文字上限のもとで約130通り。実際の数字は妥当性判定に無関係なので
    /// "1" に畳んで生成する) — に対して、演算子キーを打ってからバック
    /// スペースを打っても常に有効であることを網羅的に確認する。同じクラスの
    /// 罠が他に残っていないことの歯止め。
    func testBackspaceAfterAnyOperatorFromAnyPlainModeStringStaysValid() {
        for s in allPlainModeShapes() {
            for op in Operator.allCases {
                let afterOperator = FormulaInputRules.apply(.op(op), to: s)
                let afterBackspace = FormulaInputRules.apply(.backspace, to: afterOperator)
                XCTAssertTrue(
                    FormulaInputRules.isValidExpression(afterBackspace),
                    "op=\(op) s=\"\(s)\" afterOperator=\"\(afterOperator)\" afterBackspace=\"\(afterBackspace)\""
                )
            }
        }
    }

    /// "." を追加ではなく落とす修正が安全であることの確認: "演算子+." という
    /// 形 (キーパッド経由では作れないが、OCR等の外部由来の文字列として来る
    /// 可能性がある形。isValidExpression 自体はこれを妥当と判定する) に演算子
    /// を打つと、"." を落として演算子を追記した結果は演算子が連続してしまい
    /// (isValidExpression が拒否)、applyIfValid が候補を弾いて元の文字列の
    /// ままになる。文字列が壊れないことを固定する。
    func testOperatorAfterOperatorThenDotIsRejectedNotCorrupted() {
        XCTAssertEqual(FormulaInputRules.apply(.op(.add), to: "1+."), "1+.")
    }

    /// 演算子なしの単一金額として有効な形を全列挙する: 桁数0〜15、小数点は
    /// 無し、またはその中の1箇所。実際の数字は判定に使われないため "1" で
    /// 代表させる。約136通り。
    private func allPlainModeShapes() -> [String] {
        let maxLen = AppConstants.Limits.maxInputLength
        var shapes: [String] = []
        for digitCount in 0...maxLen {
            shapes.append(String(repeating: "1", count: digitCount))
            guard digitCount + 1 <= maxLen else { continue }
            for dotPosition in 0...digitCount {
                let before = String(repeating: "1", count: dotPosition)
                let after = String(repeating: "1", count: digitCount - dotPosition)
                shapes.append(before + "." + after)
            }
        }
        return shapes
    }

    // MARK: - displayString

    /// 内部表現は Tokenizer が読める * / - だが、画面には × ÷ − を出す。
    func testDisplayStringRewritesOperators() {
        XCTAssertEqual(FormulaInputRules.displayString("12*3/4-1+2"), "12×3÷4−1+2")
    }

    /// = は評価のきっかけで、文字列には何も足さない（評価は ViewModel の仕事）。
    func testEqualsKeyDoesNotChangeTheText() {
        XCTAssertEqual(FormulaInputRules.apply(.equals, to: "2+3"), "2+3")
    }
}
