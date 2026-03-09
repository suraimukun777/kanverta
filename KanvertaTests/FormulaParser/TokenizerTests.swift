import XCTest
@testable import Kanverta

final class TokenizerTests: XCTestCase {

    // MARK: - Basic Number Tokenization

    func testTokenizeSimpleInteger() throws {
        var tokenizer = Tokenizer(input: "42")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [.number(42)])
    }

    func testTokenizeDecimalNumber() throws {
        var tokenizer = Tokenizer(input: "3.14")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [.number(3.14)])
    }

    func testTokenizeLargeNumber() throws {
        var tokenizer = Tokenizer(input: "999999")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [.number(999999)])
    }

    // MARK: - Operators

    func testTokenizeAddition() throws {
        var tokenizer = Tokenizer(input: "1 + 2")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [.number(1), .op(.add), .number(2)])
    }

    func testTokenizeAllOperators() throws {
        var tokenizer = Tokenizer(input: "1+2-3*4/5")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [
            .number(1), .op(.add),
            .number(2), .op(.subtract),
            .number(3), .op(.multiply),
            .number(4), .op(.divide),
            .number(5),
        ])
    }

    // MARK: - Units

    func testTokenizeUnitAfterNumber() throws {
        var tokenizer = Tokenizer(input: "100 USD")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [.number(100), .unit("USD")])
    }

    func testTokenizeUnitIsUppercased() throws {
        var tokenizer = Tokenizer(input: "50 eur")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [.number(50), .unit("EUR")])
    }

    // MARK: - Currency Symbols

    func testTokenizeDollarSign() throws {
        var tokenizer = Tokenizer(input: "$100")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [.unit("USD"), .number(100)])
    }

    func testTokenizeEuroSign() throws {
        var tokenizer = Tokenizer(input: "\u{20AC}50")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [.unit("EUR"), .number(50)])
    }

    func testTokenizePoundSign() throws {
        var tokenizer = Tokenizer(input: "\u{00A3}75")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [.unit("GBP"), .number(75)])
    }

    func testTokenizeYenSign() throws {
        var tokenizer = Tokenizer(input: "\u{00A5}1000")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [.unit("JPY"), .number(1000)])
    }

    // MARK: - Parentheses

    func testTokenizeParentheses() throws {
        var tokenizer = Tokenizer(input: "(1 + 2)")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [.openParen, .number(1), .op(.add), .number(2), .closeParen])
    }

    func testTokenizeNestedParentheses() throws {
        var tokenizer = Tokenizer(input: "((3))")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [.openParen, .openParen, .number(3), .closeParen, .closeParen])
    }

    // MARK: - Whitespace

    func testTokenizeIgnoresWhitespace() throws {
        var tokenizer = Tokenizer(input: "  1  +  2  ")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [.number(1), .op(.add), .number(2)])
    }

    // MARK: - Error Cases

    func testTokenizeUnexpectedCharacter() {
        var tokenizer = Tokenizer(input: "1 @ 2")
        XCTAssertThrowsError(try tokenizer.tokenize()) { error in
            guard case FormulaError.unexpectedCharacter(let ch, _) = error else {
                XCTFail("Expected unexpectedCharacter error")
                return
            }
            XCTAssertEqual(ch, "@")
        }
    }

    func testTokenizeInputTooLong() {
        let longInput = String(repeating: "1+", count: 300)
        var tokenizer = Tokenizer(input: longInput)
        XCTAssertThrowsError(try tokenizer.tokenize()) { error in
            guard case FormulaError.inputTooLong = error else {
                XCTFail("Expected inputTooLong error, got \(error)")
                return
            }
        }
    }

    func testTokenizeNumberTooLong() {
        let longNumber = String(repeating: "9", count: 20)
        var tokenizer = Tokenizer(input: longNumber)
        XCTAssertThrowsError(try tokenizer.tokenize()) { error in
            guard case FormulaError.numberTooLong = error else {
                XCTFail("Expected numberTooLong error, got \(error)")
                return
            }
        }
    }

    func testTokenizeTooManyTokens() {
        // Create an expression with more than maxTokenCount (200) tokens
        let expression = Array(repeating: "1+", count: 101).joined() + "1"
        var tokenizer = Tokenizer(input: expression)
        XCTAssertThrowsError(try tokenizer.tokenize()) { error in
            guard case FormulaError.tooManyTokens = error else {
                XCTFail("Expected tooManyTokens error, got \(error)")
                return
            }
        }
    }

    // MARK: - Complex Expressions

    func testTokenizeComplexExpression() throws {
        var tokenizer = Tokenizer(input: "100 USD + 50 EUR")
        let tokens = try tokenizer.tokenize()
        XCTAssertEqual(tokens, [
            .number(100), .unit("USD"),
            .op(.add),
            .number(50), .unit("EUR"),
        ])
    }

    func testTokenizeEmptyInput() throws {
        var tokenizer = Tokenizer(input: "")
        let tokens = try tokenizer.tokenize()
        XCTAssertTrue(tokens.isEmpty)
    }

    func testTokenizeOnlyWhitespace() throws {
        var tokenizer = Tokenizer(input: "   ")
        let tokens = try tokenizer.tokenize()
        XCTAssertTrue(tokens.isEmpty)
    }
}
