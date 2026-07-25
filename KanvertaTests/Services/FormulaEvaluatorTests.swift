import XCTest
@testable import Kanverta

final class FormulaEvaluatorTests: XCTestCase {

    func testAddition() async throws {
        let value = try await FormulaEvaluator.evaluate("120+35+48")
        XCTAssertEqual(value, 203, accuracy: 0.001)
    }

    func testSubtraction() async throws {
        let value = try await FormulaEvaluator.evaluate("100-40")
        XCTAssertEqual(value, 60, accuracy: 0.001)
    }

    func testMultiplication() async throws {
        let value = try await FormulaEvaluator.evaluate("12*3")
        XCTAssertEqual(value, 36, accuracy: 0.001)
    }

    func testDivision() async throws {
        let value = try await FormulaEvaluator.evaluate("120/4")
        XCTAssertEqual(value, 30, accuracy: 0.001)
    }

    func testOperatorPrecedence() async throws {
        let value = try await FormulaEvaluator.evaluate("2+3*4")
        XCTAssertEqual(value, 14, accuracy: 0.001)
    }

    func testDecimals() async throws {
        let value = try await FormulaEvaluator.evaluate("1.5+2.25")
        XCTAssertEqual(value, 3.75, accuracy: 0.001)
    }

    func testPlainNumber() async throws {
        let value = try await FormulaEvaluator.evaluate("1234.5")
        XCTAssertEqual(value, 1234.5, accuracy: 0.001)
    }

    /// キーパッドでは防げない唯一の失敗。UI 側でエラー表示に繋ぐ。
    func testDivisionByZeroThrows() async {
        do {
            _ = try await FormulaEvaluator.evaluate("120/0")
            XCTFail("ゼロ除算は throw するべき")
        } catch let error as FormulaError {
            guard case .divisionByZero = error else {
                return XCTFail("divisionByZero を期待したが \(error)")
            }
        } catch {
            XCTFail("FormulaError を期待したが \(error)")
        }
    }

    /// 入力途中。エラーではあるが UI では無視される。
    func testUnfinishedExpressionThrows() async {
        do {
            _ = try await FormulaEvaluator.evaluate("120+")
            XCTFail("未完成の式は throw するべき")
        } catch {
            // 型は問わない。UI 側は divisionByZero 以外を無視する
        }
    }
}
