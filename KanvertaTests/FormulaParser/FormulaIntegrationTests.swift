import XCTest
@testable import Kanverta

/// End-to-end integration tests for the FormulaParser pipeline:
/// tokenize -> parse -> evaluate (pure arithmetic, no currency conversion).
final class FormulaIntegrationTests: XCTestCase {

    // MARK: - Helper

    private struct NoOpProvider: ConversionProvider {
        func convert(value: Double, fromUnit: String, toUnit: String) async throws -> Double {
            throw FormulaError.conversionFailed("No provider")
        }
    }

    private func evaluate(_ expression: String) async throws -> Double {
        var tokenizer = Tokenizer(input: expression)
        let tokens = try tokenizer.tokenize()
        var parser = Parser(tokens: tokens)
        let ast = try parser.parse()
        var evaluator = Evaluator(provider: NoOpProvider())
        let result = try await evaluator.evaluate(node: ast, expression: expression)
        return result.value
    }

    // MARK: - Basic Arithmetic

    func testSimpleAddition() async throws {
        let result = try await evaluate("2 + 3")
        XCTAssertEqual(result, 5, accuracy: 0.001)
    }

    func testSimpleSubtraction() async throws {
        let result = try await evaluate("10 - 4")
        XCTAssertEqual(result, 6, accuracy: 0.001)
    }

    func testSimpleMultiplication() async throws {
        let result = try await evaluate("6 * 7")
        XCTAssertEqual(result, 42, accuracy: 0.001)
    }

    func testSimpleDivision() async throws {
        let result = try await evaluate("100 / 4")
        XCTAssertEqual(result, 25, accuracy: 0.001)
    }

    // MARK: - Operator Precedence

    func testMultiplicationBeforeAddition() async throws {
        // 2 + 3 * 4 = 2 + 12 = 14
        let result = try await evaluate("2 + 3 * 4")
        XCTAssertEqual(result, 14, accuracy: 0.001)
    }

    func testDivisionBeforeSubtraction() async throws {
        // 20 - 12 / 4 = 20 - 3 = 17
        let result = try await evaluate("20 - 12 / 4")
        XCTAssertEqual(result, 17, accuracy: 0.001)
    }

    func testMultipleMultiplications() async throws {
        // 2 * 3 * 4 = 24
        let result = try await evaluate("2 * 3 * 4")
        XCTAssertEqual(result, 24, accuracy: 0.001)
    }

    func testMixedPrecedence() async throws {
        // 1 + 2 * 3 - 4 / 2 = 1 + 6 - 2 = 5
        let result = try await evaluate("1 + 2 * 3 - 4 / 2")
        XCTAssertEqual(result, 5, accuracy: 0.001)
    }

    // MARK: - Parentheses

    func testParenthesesOverridePrecedence() async throws {
        // (2 + 3) * 4 = 5 * 4 = 20
        let result = try await evaluate("(2 + 3) * 4")
        XCTAssertEqual(result, 20, accuracy: 0.001)
    }

    func testNestedParentheses() async throws {
        // ((2 + 3) * (4 - 1)) = 5 * 3 = 15
        let result = try await evaluate("((2 + 3) * (4 - 1))")
        XCTAssertEqual(result, 15, accuracy: 0.001)
    }

    func testDeeplyNestedParentheses() async throws {
        // (((5))) = 5
        let result = try await evaluate("(((5)))")
        XCTAssertEqual(result, 5, accuracy: 0.001)
    }

    func testParenthesesOnRight() async throws {
        // 10 / (2 + 3) = 10 / 5 = 2
        let result = try await evaluate("10 / (2 + 3)")
        XCTAssertEqual(result, 2, accuracy: 0.001)
    }

    // MARK: - Unary Minus

    func testUnaryMinus() async throws {
        let result = try await evaluate("-5")
        XCTAssertEqual(result, -5, accuracy: 0.001)
    }

    func testUnaryMinusInExpression() async throws {
        // -5 + 10 = 5
        let result = try await evaluate("-5 + 10")
        XCTAssertEqual(result, 5, accuracy: 0.001)
    }

    // MARK: - Decimal Numbers

    func testDecimalArithmetic() async throws {
        let result = try await evaluate("3.14 * 2")
        XCTAssertEqual(result, 6.28, accuracy: 0.001)
    }

    func testSmallDecimalDivision() async throws {
        let result = try await evaluate("1 / 3")
        XCTAssertEqual(result, 0.3333, accuracy: 0.001)
    }

    // MARK: - Error Cases

    func testDivisionByZero() async {
        do {
            _ = try await evaluate("10 / 0")
            XCTFail("Expected divisionByZero error")
        } catch {
            guard case FormulaError.divisionByZero = error else {
                XCTFail("Expected divisionByZero error, got \(error)")
                return
            }
        }
    }

    func testEmptyExpression() async {
        do {
            _ = try await evaluate("")
            XCTFail("Expected emptyExpression error")
        } catch {
            guard case FormulaError.emptyExpression = error else {
                XCTFail("Expected emptyExpression error, got \(error)")
                return
            }
        }
    }

    func testUnmatchedParenthesis() async {
        do {
            _ = try await evaluate("(2 + 3")
            XCTFail("Expected missingClosingParen error")
        } catch {
            guard case FormulaError.missingClosingParen = error else {
                XCTFail("Expected missingClosingParen error, got \(error)")
                return
            }
        }
    }

    func testInvalidCharacter() async {
        do {
            _ = try await evaluate("2 @ 3")
            XCTFail("Expected unexpectedCharacter error")
        } catch {
            guard case FormulaError.unexpectedCharacter(_, _) = error else {
                XCTFail("Expected unexpectedCharacter error, got \(error)")
                return
            }
        }
    }

    // MARK: - Complex Expressions

    func testComplexExpression() async throws {
        // (10 + 5) * 2 - 3 = 15 * 2 - 3 = 30 - 3 = 27
        let result = try await evaluate("(10 + 5) * 2 - 3")
        XCTAssertEqual(result, 27, accuracy: 0.001)
    }

    func testChainedAdditions() async throws {
        // 1 + 2 + 3 + 4 + 5 = 15
        let result = try await evaluate("1 + 2 + 3 + 4 + 5")
        XCTAssertEqual(result, 15, accuracy: 0.001)
    }

    func testChainedSubtractions() async throws {
        // 100 - 20 - 30 - 10 = 40
        let result = try await evaluate("100 - 20 - 30 - 10")
        XCTAssertEqual(result, 40, accuracy: 0.001)
    }

    // MARK: - With Currency Units (Mock Conversion)

    func testCurrencyExpressionWithMockProvider() async throws {
        let provider = MockConversionProviderIntegration(rates: [
            "USD": ["JPY": 150.0],
            "EUR": ["JPY": 160.0],
        ])

        var tokenizer = Tokenizer(input: "100 USD + 50 EUR")
        let tokens = try tokenizer.tokenize()
        var parser = Parser(tokens: tokens)
        let ast = try parser.parse()
        var evaluator = Evaluator(provider: provider, targetUnit: "JPY")
        let result = try await evaluator.evaluate(node: ast, expression: "100 USD + 50 EUR")

        // 100 * 150 + 50 * 160 = 15000 + 8000 = 23000
        XCTAssertEqual(result.value, 23000, accuracy: 0.001)
        XCTAssertEqual(result.targetUnit, "JPY")
    }

    func testCurrencySymbolExpression() async throws {
        let provider = MockConversionProviderIntegration(rates: [
            "USD": ["EUR": 0.92],
        ])

        var tokenizer = Tokenizer(input: "$200")
        let tokens = try tokenizer.tokenize()
        var parser = Parser(tokens: tokens)
        let ast = try parser.parse()
        var evaluator = Evaluator(provider: provider, targetUnit: "EUR")
        let result = try await evaluator.evaluate(node: ast, expression: "$200")

        // 200 * 0.92 = 184
        XCTAssertEqual(result.value, 184, accuracy: 0.001)
        XCTAssertEqual(result.targetUnit, "EUR")
    }
}

// MARK: - Mock Provider

private struct MockConversionProviderIntegration: ConversionProvider {
    let rates: [String: [String: Double]]

    func convert(value: Double, fromUnit: String, toUnit: String) async throws -> Double {
        guard let rateMap = rates[fromUnit], let rate = rateMap[toUnit] else {
            throw FormulaError.conversionFailed("No rate for \(fromUnit) -> \(toUnit)")
        }
        return value * rate
    }
}
