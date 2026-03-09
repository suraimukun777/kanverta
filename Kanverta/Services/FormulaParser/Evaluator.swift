import Foundation
import OSLog

protocol ConversionProvider {
    func convert(value: Double, fromUnit: String, toUnit: String) async throws -> Double
}

struct Evaluator {
    private let provider: ConversionProvider
    private let targetUnit: String?
    private var breakdown: [String] = []

    init(provider: ConversionProvider, targetUnit: String? = nil) {
        self.provider = provider
        self.targetUnit = targetUnit
    }

    mutating func evaluate(node: ASTNode, expression: String) async throws -> FormulaResult {
        let resolvedTarget = targetUnit ?? detectTargetUnit(from: node)

        guard let finalTarget = resolvedTarget else {
            // Pure arithmetic, no units
            let value = try await evaluateNode(node, targetUnit: nil)
            return FormulaResult(
                value: value,
                targetUnit: "",
                breakdown: breakdown,
                expression: expression
            )
        }

        let value = try await evaluateNode(node, targetUnit: finalTarget)

        Logger.formula.info("Evaluated formula: \(expression) = \(value) \(finalTarget)")

        return FormulaResult(
            value: value,
            targetUnit: finalTarget,
            breakdown: breakdown,
            expression: expression
        )
    }

    private mutating func evaluateNode(_ node: ASTNode, targetUnit: String?) async throws -> Double {
        switch node {
        case .value(let amount, let unit):
            guard let unit else { return amount }
            guard let target = targetUnit else { return amount }

            if unit == target {
                return amount
            }

            let converted = try await provider.convert(value: amount, fromUnit: unit, toUnit: target)
            let fromStr = NumberFormattingHelper.formatDecimal(amount, maxDecimals: 2)
            let toStr = NumberFormattingHelper.formatDecimal(converted, maxDecimals: 2)
            breakdown.append("\(fromStr) \(unit) → \(toStr) \(target)")
            return converted

        case .binaryOp(let op, let left, let right):
            let leftVal = try await evaluateNode(left, targetUnit: targetUnit)
            let rightVal: Double

            switch op {
            case .multiply, .divide:
                // For multiply/divide, the right side might be dimensionless
                let rightUnit = extractUnit(from: right)
                if rightUnit == nil {
                    rightVal = try await evaluateNode(right, targetUnit: nil)
                } else {
                    rightVal = try await evaluateNode(right, targetUnit: targetUnit)
                }
            case .add, .subtract:
                rightVal = try await evaluateNode(right, targetUnit: targetUnit)
            }

            let result: Double
            switch op {
            case .add:
                result = leftVal + rightVal
            case .subtract:
                result = leftVal - rightVal
            case .multiply:
                result = leftVal * rightVal
            case .divide:
                guard rightVal != 0 else {
                    throw FormulaError.divisionByZero
                }
                result = leftVal / rightVal
            }

            guard result.isFinite else {
                throw FormulaError.numberTooLong("Result overflow")
            }
            return result
        }
    }

    private func detectTargetUnit(from node: ASTNode) -> String? {
        switch node {
        case .value(_, let unit):
            return unit
        case .binaryOp(_, let left, let right):
            return detectTargetUnit(from: left) ?? detectTargetUnit(from: right)
        }
    }

    private func extractUnit(from node: ASTNode) -> String? {
        switch node {
        case .value(_, let unit):
            return unit
        case .binaryOp(_, let left, let right):
            return extractUnit(from: left) ?? extractUnit(from: right)
        }
    }
}
