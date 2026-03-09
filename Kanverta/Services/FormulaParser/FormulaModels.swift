import Foundation

enum Token: Equatable {
    case number(Double)
    case unit(String)
    case op(Operator)
    case openParen
    case closeParen
}

enum Operator: String, CaseIterable {
    case add = "+"
    case subtract = "-"
    case multiply = "*"
    case divide = "/"

    var precedence: Int {
        switch self {
        case .add, .subtract: return 1
        case .multiply, .divide: return 2
        }
    }

    var symbol: String { rawValue }
}

indirect enum ASTNode {
    case value(amount: Double, unit: String?)
    case binaryOp(op: Operator, left: ASTNode, right: ASTNode)
}

struct FormulaResult {
    let value: Double
    let targetUnit: String
    let breakdown: [String]
    let expression: String
}

enum FormulaError: LocalizedError {
    case unexpectedCharacter(Character, position: Int)
    case unexpectedToken(Token, position: Int)
    case unexpectedEndOfInput
    case missingClosingParen
    case invalidNumber(String)
    case unknownUnit(String)
    case incompatibleUnits(String, String)
    case divisionByZero
    case emptyExpression
    case conversionFailed(String)
    case inputTooLong(Int)
    case nestingTooDeep(Int)
    case tooManyTokens(Int)
    case numberTooLong(String)

    var errorDescription: String? {
        switch self {
        case .unexpectedCharacter(let ch, let pos):
            return "Unexpected character '\(ch)' at position \(pos)"
        case .unexpectedToken(_, let pos):
            return "Unexpected token at position \(pos)"
        case .unexpectedEndOfInput:
            return "Unexpected end of input"
        case .missingClosingParen:
            return "Missing closing parenthesis"
        case .invalidNumber(let s):
            return "Invalid number: \(s)"
        case .unknownUnit(let u):
            return "Unknown unit: \(u)"
        case .incompatibleUnits(let a, let b):
            return "Cannot mix \(a) and \(b) without conversion"
        case .divisionByZero:
            return "Division by zero"
        case .emptyExpression:
            return "Empty expression"
        case .conversionFailed(let msg):
            return "Conversion failed: \(msg)"
        case .inputTooLong(let limit):
            return String(localized: "error.formula.inputTooLong \(limit)")
        case .nestingTooDeep(let limit):
            return String(localized: "error.formula.nestingTooDeep \(limit)")
        case .tooManyTokens(let limit):
            return String(localized: "error.formula.tooManyTokens \(limit)")
        case .numberTooLong(let number):
            return String(localized: "error.formula.numberTooLong \(number)")
        }
    }
}
