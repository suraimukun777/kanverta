import Foundation
import OSLog

struct Parser {
    private let tokens: [Token]
    private var position: Int
    private var nestingDepth: Int = 0

    init(tokens: [Token]) {
        self.tokens = tokens
        self.position = 0
    }

    mutating func parse() throws -> ASTNode {
        guard !tokens.isEmpty else {
            throw FormulaError.emptyExpression
        }

        let node = try parseExpression()

        if position < tokens.count {
            throw FormulaError.unexpectedToken(tokens[position], position: position)
        }

        Logger.formula.debug("Parsed AST successfully")
        return node
    }

    // Expression: term (('+' | '-') term)*
    private mutating func parseExpression() throws -> ASTNode {
        var left = try parseTerm()

        while let token = peek(), case .op(let op) = token,
              op == .add || op == .subtract {
            advance()
            let right = try parseTerm()
            left = .binaryOp(op: op, left: left, right: right)
        }

        return left
    }

    // Term: primary (('*' | '/') primary)*
    private mutating func parseTerm() throws -> ASTNode {
        var left = try parsePrimary()

        while let token = peek(), case .op(let op) = token,
              op == .multiply || op == .divide {
            advance()
            let right = try parsePrimary()
            left = .binaryOp(op: op, left: left, right: right)
        }

        return left
    }

    // Primary: number [unit] | unit number | '(' expression ')'
    private mutating func parsePrimary() throws -> ASTNode {
        guard let token = peek() else {
            throw FormulaError.unexpectedEndOfInput
        }

        switch token {
        case .number(let value):
            advance()
            // Check for optional unit after number
            if let next = peek(), case .unit(let unit) = next {
                advance()
                return .value(amount: value, unit: unit)
            }
            return .value(amount: value, unit: nil)

        case .unit(let unit):
            // Unit before number (e.g., $100, USD 50)
            advance()
            if let next = peek(), case .number(let value) = next {
                advance()
                // Check for another unit after the number (ignore, unit already set)
                return .value(amount: value, unit: unit)
            }
            // Lone unit without number - treat as 1 unit
            return .value(amount: 1, unit: unit)

        case .openParen:
            nestingDepth += 1
            guard nestingDepth <= AppConstants.FormulaParser.maxNestingDepth else {
                throw FormulaError.nestingTooDeep(AppConstants.FormulaParser.maxNestingDepth)
            }
            advance()
            let expr = try parseExpression()
            guard let closing = peek(), closing == .closeParen else {
                throw FormulaError.missingClosingParen
            }
            advance()
            nestingDepth -= 1
            return expr

        case .op(let op) where op == .subtract:
            // Unary minus
            advance()
            let node = try parsePrimary()
            return .binaryOp(op: .multiply, left: .value(amount: -1, unit: nil), right: node)

        default:
            throw FormulaError.unexpectedToken(token, position: position)
        }
    }

    private func peek() -> Token? {
        guard position < tokens.count else { return nil }
        return tokens[position]
    }

    private mutating func advance() {
        position += 1
    }
}
