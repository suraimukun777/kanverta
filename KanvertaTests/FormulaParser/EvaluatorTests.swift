import XCTest
@testable import Kanverta

/// Mock conversion provider for testing the Evaluator without real API calls.
private struct MockConversionProvider: ConversionProvider {
    let rates: [String: [String: Double]]

    func convert(value: Double, fromUnit: String, toUnit: String) async throws -> Double {
        guard let rateMap = rates[fromUnit], let rate = rateMap[toUnit] else {
            throw FormulaError.conversionFailed("No rate for \(fromUnit) -> \(toUnit)")
        }
        return value * rate
    }
}

final class EvaluatorTests: XCTestCase {

    // MARK: - Pure Arithmetic

    func testEvaluateSimpleNumber() async throws {
        let node = ASTNode.value(amount: 42, unit: nil)
        let provider = MockConversionProvider(rates: [:])
        var evaluator = Evaluator(provider: provider)
        let result = try await evaluator.evaluate(node: node, expression: "42")
        XCTAssertEqual(result.value, 42, accuracy: 0.001)
        XCTAssertEqual(result.targetUnit, "")
    }

    func testEvaluateAddition() async throws {
        let node = ASTNode.binaryOp(
            op: .add,
            left: .value(amount: 10, unit: nil),
            right: .value(amount: 20, unit: nil)
        )
        let provider = MockConversionProvider(rates: [:])
        var evaluator = Evaluator(provider: provider)
        let result = try await evaluator.evaluate(node: node, expression: "10+20")
        XCTAssertEqual(result.value, 30, accuracy: 0.001)
    }

    func testEvaluateSubtraction() async throws {
        let node = ASTNode.binaryOp(
            op: .subtract,
            left: .value(amount: 50, unit: nil),
            right: .value(amount: 20, unit: nil)
        )
        let provider = MockConversionProvider(rates: [:])
        var evaluator = Evaluator(provider: provider)
        let result = try await evaluator.evaluate(node: node, expression: "50-20")
        XCTAssertEqual(result.value, 30, accuracy: 0.001)
    }

    func testEvaluateMultiplication() async throws {
        let node = ASTNode.binaryOp(
            op: .multiply,
            left: .value(amount: 6, unit: nil),
            right: .value(amount: 7, unit: nil)
        )
        let provider = MockConversionProvider(rates: [:])
        var evaluator = Evaluator(provider: provider)
        let result = try await evaluator.evaluate(node: node, expression: "6*7")
        XCTAssertEqual(result.value, 42, accuracy: 0.001)
    }

    func testEvaluateDivision() async throws {
        let node = ASTNode.binaryOp(
            op: .divide,
            left: .value(amount: 100, unit: nil),
            right: .value(amount: 4, unit: nil)
        )
        let provider = MockConversionProvider(rates: [:])
        var evaluator = Evaluator(provider: provider)
        let result = try await evaluator.evaluate(node: node, expression: "100/4")
        XCTAssertEqual(result.value, 25, accuracy: 0.001)
    }

    func testEvaluateDivisionByZero() async {
        let node = ASTNode.binaryOp(
            op: .divide,
            left: .value(amount: 10, unit: nil),
            right: .value(amount: 0, unit: nil)
        )
        let provider = MockConversionProvider(rates: [:])
        var evaluator = Evaluator(provider: provider)

        do {
            _ = try await evaluator.evaluate(node: node, expression: "10/0")
            XCTFail("Expected divisionByZero error")
        } catch {
            guard case FormulaError.divisionByZero = error else {
                XCTFail("Expected divisionByZero error, got \(error)")
                return
            }
        }
    }

    // MARK: - With Units (Currency Conversion)

    func testEvaluateSameUnit() async throws {
        let node = ASTNode.value(amount: 100, unit: "USD")
        let provider = MockConversionProvider(rates: [:])
        var evaluator = Evaluator(provider: provider, targetUnit: "USD")
        let result = try await evaluator.evaluate(node: node, expression: "100 USD")
        XCTAssertEqual(result.value, 100, accuracy: 0.001)
        XCTAssertEqual(result.targetUnit, "USD")
    }

    func testEvaluateConversion() async throws {
        let node = ASTNode.value(amount: 100, unit: "USD")
        let provider = MockConversionProvider(rates: ["USD": ["JPY": 150.0]])
        var evaluator = Evaluator(provider: provider, targetUnit: "JPY")
        let result = try await evaluator.evaluate(node: node, expression: "100 USD")
        XCTAssertEqual(result.value, 15000, accuracy: 0.001)
        XCTAssertEqual(result.targetUnit, "JPY")
    }

    func testEvaluateAdditionWithConversion() async throws {
        // 100 USD + 50 EUR -> all converted to JPY
        let node = ASTNode.binaryOp(
            op: .add,
            left: .value(amount: 100, unit: "USD"),
            right: .value(amount: 50, unit: "EUR")
        )
        let provider = MockConversionProvider(rates: [
            "USD": ["JPY": 150.0],
            "EUR": ["JPY": 160.0],
        ])
        var evaluator = Evaluator(provider: provider, targetUnit: "JPY")
        let result = try await evaluator.evaluate(node: node, expression: "100 USD + 50 EUR")
        // 100*150 + 50*160 = 15000 + 8000 = 23000
        XCTAssertEqual(result.value, 23000, accuracy: 0.001)
    }

    func testEvaluateMultiplyByDimensionless() async throws {
        // 100 USD * 2
        let node = ASTNode.binaryOp(
            op: .multiply,
            left: .value(amount: 100, unit: "USD"),
            right: .value(amount: 2, unit: nil)
        )
        let provider = MockConversionProvider(rates: [:])
        var evaluator = Evaluator(provider: provider, targetUnit: "USD")
        let result = try await evaluator.evaluate(node: node, expression: "100 USD * 2")
        XCTAssertEqual(result.value, 200, accuracy: 0.001)
    }

    // MARK: - Target Unit Detection

    func testEvaluateAutoDetectsTargetUnit() async throws {
        let node = ASTNode.value(amount: 100, unit: "EUR")
        let provider = MockConversionProvider(rates: [:])
        var evaluator = Evaluator(provider: provider)
        let result = try await evaluator.evaluate(node: node, expression: "100 EUR")
        XCTAssertEqual(result.targetUnit, "EUR")
        XCTAssertEqual(result.value, 100, accuracy: 0.001)
    }

    // MARK: - Breakdown

    func testEvaluateBreakdownContainsConversionStep() async throws {
        let node = ASTNode.value(amount: 100, unit: "USD")
        let provider = MockConversionProvider(rates: ["USD": ["JPY": 150.0]])
        var evaluator = Evaluator(provider: provider, targetUnit: "JPY")
        let result = try await evaluator.evaluate(node: node, expression: "100 USD")
        XCTAssertFalse(result.breakdown.isEmpty)
    }
}
