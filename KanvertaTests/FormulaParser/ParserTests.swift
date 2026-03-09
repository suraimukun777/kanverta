import XCTest
@testable import Kanverta

final class ParserTests: XCTestCase {

    // MARK: - Helper

    private func parse(_ tokens: [Token]) throws -> ASTNode {
        var parser = Parser(tokens: tokens)
        return try parser.parse()
    }

    // MARK: - Simple Values

    func testParseSingleNumber() throws {
        let node = try parse([.number(42)])
        guard case .value(let amount, let unit) = node else {
            XCTFail("Expected value node")
            return
        }
        XCTAssertEqual(amount, 42)
        XCTAssertNil(unit)
    }

    func testParseNumberWithUnit() throws {
        let node = try parse([.number(100), .unit("USD")])
        guard case .value(let amount, let unit) = node else {
            XCTFail("Expected value node")
            return
        }
        XCTAssertEqual(amount, 100)
        XCTAssertEqual(unit, "USD")
    }

    func testParseUnitBeforeNumber() throws {
        let node = try parse([.unit("USD"), .number(50)])
        guard case .value(let amount, let unit) = node else {
            XCTFail("Expected value node")
            return
        }
        XCTAssertEqual(amount, 50)
        XCTAssertEqual(unit, "USD")
    }

    func testParseLoneUnit() throws {
        let node = try parse([.unit("EUR")])
        guard case .value(let amount, let unit) = node else {
            XCTFail("Expected value node")
            return
        }
        XCTAssertEqual(amount, 1)
        XCTAssertEqual(unit, "EUR")
    }

    // MARK: - Binary Operations

    func testParseAddition() throws {
        let node = try parse([.number(1), .op(.add), .number(2)])
        guard case .binaryOp(let op, let left, let right) = node else {
            XCTFail("Expected binaryOp node")
            return
        }
        XCTAssertEqual(op, .add)
        guard case .value(let lVal, _) = left else { XCTFail("Expected value"); return }
        guard case .value(let rVal, _) = right else { XCTFail("Expected value"); return }
        XCTAssertEqual(lVal, 1)
        XCTAssertEqual(rVal, 2)
    }

    func testParseMultiplication() throws {
        let node = try parse([.number(3), .op(.multiply), .number(4)])
        guard case .binaryOp(let op, _, _) = node else {
            XCTFail("Expected binaryOp node")
            return
        }
        XCTAssertEqual(op, .multiply)
    }

    // MARK: - Operator Precedence

    func testParsePrecedenceMultiplyBeforeAdd() throws {
        // 1 + 2 * 3 should parse as 1 + (2 * 3)
        let node = try parse([
            .number(1), .op(.add), .number(2), .op(.multiply), .number(3),
        ])
        guard case .binaryOp(let op, _, let right) = node else {
            XCTFail("Expected binaryOp node")
            return
        }
        XCTAssertEqual(op, .add)
        guard case .binaryOp(let rightOp, _, _) = right else {
            XCTFail("Expected multiply node on right")
            return
        }
        XCTAssertEqual(rightOp, .multiply)
    }

    // MARK: - Parentheses

    func testParseParenthesizedExpression() throws {
        // (1 + 2) * 3
        let node = try parse([
            .openParen, .number(1), .op(.add), .number(2), .closeParen,
            .op(.multiply), .number(3),
        ])
        guard case .binaryOp(let op, let left, _) = node else {
            XCTFail("Expected binaryOp node")
            return
        }
        XCTAssertEqual(op, .multiply)
        guard case .binaryOp(let innerOp, _, _) = left else {
            XCTFail("Expected inner add")
            return
        }
        XCTAssertEqual(innerOp, .add)
    }

    // MARK: - Unary Minus

    func testParseUnaryMinus() throws {
        // -5
        let node = try parse([.op(.subtract), .number(5)])
        guard case .binaryOp(let op, let left, let right) = node else {
            XCTFail("Expected binaryOp node for unary minus")
            return
        }
        XCTAssertEqual(op, .multiply)
        guard case .value(let lVal, _) = left else { XCTFail("Expected value -1"); return }
        XCTAssertEqual(lVal, -1)
        guard case .value(let rVal, _) = right else { XCTFail("Expected value 5"); return }
        XCTAssertEqual(rVal, 5)
    }

    // MARK: - Error Cases

    func testParseEmptyTokens() {
        XCTAssertThrowsError(try parse([])) { error in
            guard case FormulaError.emptyExpression = error else {
                XCTFail("Expected emptyExpression error")
                return
            }
        }
    }

    func testParseMissingClosingParen() {
        XCTAssertThrowsError(try parse([.openParen, .number(1)])) { error in
            guard case FormulaError.missingClosingParen = error else {
                XCTFail("Expected missingClosingParen error, got \(error)")
                return
            }
        }
    }

    func testParseUnexpectedTokenAtEnd() {
        XCTAssertThrowsError(try parse([.number(1), .number(2)])) { error in
            guard case FormulaError.unexpectedToken = error else {
                XCTFail("Expected unexpectedToken error, got \(error)")
                return
            }
        }
    }

    func testParseUnexpectedEndOfInput() {
        XCTAssertThrowsError(try parse([.number(1), .op(.add)])) { error in
            guard case FormulaError.unexpectedEndOfInput = error else {
                XCTFail("Expected unexpectedEndOfInput error, got \(error)")
                return
            }
        }
    }

    func testParseNestingTooDeep() {
        // Create tokens with nesting deeper than maxNestingDepth (10)
        var tokens: [Token] = []
        for _ in 0...11 {
            tokens.append(.openParen)
        }
        tokens.append(.number(1))
        for _ in 0...11 {
            tokens.append(.closeParen)
        }

        XCTAssertThrowsError(try parse(tokens)) { error in
            guard case FormulaError.nestingTooDeep = error else {
                XCTFail("Expected nestingTooDeep error, got \(error)")
                return
            }
        }
    }
}
