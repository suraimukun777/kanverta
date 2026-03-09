import XCTest
@testable import Kanverta

final class FormulaModelsTests: XCTestCase {

    // MARK: - Token Equatable

    func testTokenNumberEquality() {
        XCTAssertEqual(Token.number(42), Token.number(42))
        XCTAssertNotEqual(Token.number(42), Token.number(43))
    }

    func testTokenUnitEquality() {
        XCTAssertEqual(Token.unit("USD"), Token.unit("USD"))
        XCTAssertNotEqual(Token.unit("USD"), Token.unit("EUR"))
    }

    func testTokenOpEquality() {
        XCTAssertEqual(Token.op(.add), Token.op(.add))
        XCTAssertNotEqual(Token.op(.add), Token.op(.subtract))
    }

    func testTokenParenEquality() {
        XCTAssertEqual(Token.openParen, Token.openParen)
        XCTAssertEqual(Token.closeParen, Token.closeParen)
        XCTAssertNotEqual(Token.openParen, Token.closeParen)
    }

    func testTokenCrossCategoryInequality() {
        XCTAssertNotEqual(Token.number(1), Token.unit("1"))
        XCTAssertNotEqual(Token.openParen, Token.number(0))
    }

    // MARK: - Operator

    func testOperatorPrecedence() {
        XCTAssertEqual(Operator.add.precedence, 1)
        XCTAssertEqual(Operator.subtract.precedence, 1)
        XCTAssertEqual(Operator.multiply.precedence, 2)
        XCTAssertEqual(Operator.divide.precedence, 2)
    }

    func testOperatorSymbol() {
        XCTAssertEqual(Operator.add.symbol, "+")
        XCTAssertEqual(Operator.subtract.symbol, "-")
        XCTAssertEqual(Operator.multiply.symbol, "*")
        XCTAssertEqual(Operator.divide.symbol, "/")
    }

    func testOperatorRawValue() {
        XCTAssertEqual(Operator(rawValue: "+"), .add)
        XCTAssertEqual(Operator(rawValue: "-"), .subtract)
        XCTAssertEqual(Operator(rawValue: "*"), .multiply)
        XCTAssertEqual(Operator(rawValue: "/"), .divide)
        XCTAssertNil(Operator(rawValue: "%"))
    }

    func testOperatorAllCases() {
        XCTAssertEqual(Operator.allCases.count, 4)
    }

    // MARK: - FormulaResult

    func testFormulaResultProperties() {
        let result = FormulaResult(
            value: 150.0,
            targetUnit: "JPY",
            breakdown: ["100 USD -> 150 JPY"],
            expression: "100 USD"
        )
        XCTAssertEqual(result.value, 150.0)
        XCTAssertEqual(result.targetUnit, "JPY")
        XCTAssertEqual(result.breakdown.count, 1)
        XCTAssertEqual(result.expression, "100 USD")
    }

    // MARK: - FormulaError

    func testFormulaErrorDescriptions() {
        XCTAssertNotNil(FormulaError.unexpectedCharacter("@", position: 0).errorDescription)
        XCTAssertNotNil(FormulaError.unexpectedToken(.number(0), position: 0).errorDescription)
        XCTAssertNotNil(FormulaError.unexpectedEndOfInput.errorDescription)
        XCTAssertNotNil(FormulaError.missingClosingParen.errorDescription)
        XCTAssertNotNil(FormulaError.invalidNumber("abc").errorDescription)
        XCTAssertNotNil(FormulaError.unknownUnit("XYZ").errorDescription)
        XCTAssertNotNil(FormulaError.incompatibleUnits("USD", "kg").errorDescription)
        XCTAssertNotNil(FormulaError.divisionByZero.errorDescription)
        XCTAssertNotNil(FormulaError.emptyExpression.errorDescription)
        XCTAssertNotNil(FormulaError.conversionFailed("test").errorDescription)
    }

    func testFormulaErrorValidationDescriptions() {
        XCTAssertNotNil(FormulaError.inputTooLong(500).errorDescription)
        XCTAssertNotNil(FormulaError.nestingTooDeep(10).errorDescription)
        XCTAssertNotNil(FormulaError.tooManyTokens(200).errorDescription)
        XCTAssertNotNil(FormulaError.numberTooLong("12345").errorDescription)
    }

    // MARK: - AppError

    func testAppErrorDescriptions() {
        XCTAssertNotNil(AppError.networkUnavailable.errorDescription)
        XCTAssertNotNil(AppError.apiError("timeout").errorDescription)
        XCTAssertNotNil(AppError.rateLimitExceeded.errorDescription)
        XCTAssertNotNil(AppError.invalidConversion("test").errorDescription)
        XCTAssertNotNil(AppError.formulaParseError("bad input").errorDescription)
        XCTAssertNotNil(AppError.ocrFailed("no text").errorDescription)
        XCTAssertNotNil(AppError.cameraPermissionDenied.errorDescription)
        XCTAssertNotNil(AppError.dataCorrupted.errorDescription)
        XCTAssertNotNil(AppError.unknownUnit("XYZ").errorDescription)
        XCTAssertNotNil(AppError.divisionByZero.errorDescription)
    }
}
