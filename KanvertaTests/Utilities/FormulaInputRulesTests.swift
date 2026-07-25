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

    /// "1." のまま演算子を打たれたら 0 を補って式を壊さない。
    func testOperatorAfterTrailingDecimalCompletesNumber() {
        XCTAssertEqual(FormulaInputRules.apply(.op(.add), to: "1."), "1.0+")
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

    // MARK: - displayString

    /// 内部表現は Tokenizer が読める * / - だが、画面には × ÷ − を出す。
    func testDisplayStringRewritesOperators() {
        XCTAssertEqual(FormulaInputRules.displayString("12*3/4-1+2"), "12×3÷4−1+2")
    }
}
