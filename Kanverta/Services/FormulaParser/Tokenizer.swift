import Foundation
import OSLog

struct Tokenizer {
    private let input: String
    private var position: String.Index
    private let endIndex: String.Index

    private static let currencySymbolMap: [Character: String] = [
        "$": "USD",
        "€": "EUR",
        "£": "GBP",
        "¥": "JPY",
    ]

    init(input: String) {
        self.input = input
        self.position = input.startIndex
        self.endIndex = input.endIndex
    }

    mutating func tokenize() throws -> [Token] {
        // Validate input length
        guard input.count <= AppConstants.FormulaParser.maxInputLength else {
            throw FormulaError.inputTooLong(AppConstants.FormulaParser.maxInputLength)
        }

        var tokens: [Token] = []

        while position < endIndex {
            let ch = input[position]

            if ch.isWhitespace {
                advance()
                continue
            }

            if ch.isNumber || (ch == "." && peekNext()?.isNumber == true) {
                tokens.append(try scanNumber())
                try validateTokenCount(tokens.count)
                continue
            }

            if ch.isLetter {
                tokens.append(scanUnit())
                try validateTokenCount(tokens.count)
                continue
            }

            if let mapped = Self.currencySymbolMap[ch] {
                advance()
                tokens.append(.unit(mapped))
                try validateTokenCount(tokens.count)
                continue
            }

            if let op = Operator(rawValue: String(ch)) {
                tokens.append(.op(op))
                advance()
                try validateTokenCount(tokens.count)
                continue
            }

            if ch == "(" {
                tokens.append(.openParen)
                advance()
                try validateTokenCount(tokens.count)
                continue
            }

            if ch == ")" {
                tokens.append(.closeParen)
                advance()
                try validateTokenCount(tokens.count)
                continue
            }

            let offset = input.distance(from: input.startIndex, to: position)
            throw FormulaError.unexpectedCharacter(ch, position: offset)
        }

        Logger.formula.debug("Tokenized \(tokens.count) tokens from input")
        return tokens
    }

    private mutating func scanNumber() throws -> Token {
        var numStr = ""
        var hasDot = false

        while position < endIndex {
            let ch = input[position]
            if ch.isNumber {
                numStr.append(ch)
                advance()
            } else if ch == "." && !hasDot {
                hasDot = true
                numStr.append(ch)
                advance()
            } else {
                break
            }
        }

        // Reject extremely long number sequences
        let digitCount = numStr.filter(\.isNumber).count
        guard digitCount <= AppConstants.FormulaParser.maxNumberDigits else {
            throw FormulaError.numberTooLong(String(numStr.prefix(20)))
        }

        guard let value = Double(numStr) else {
            throw FormulaError.invalidNumber(numStr)
        }
        return .number(value)
    }

    private func validateTokenCount(_ count: Int) throws {
        guard count <= AppConstants.FormulaParser.maxTokenCount else {
            throw FormulaError.tooManyTokens(AppConstants.FormulaParser.maxTokenCount)
        }
    }

    private mutating func scanUnit() -> Token {
        var unitStr = ""
        while position < endIndex && input[position].isLetter {
            unitStr.append(input[position])
            advance()
        }
        return .unit(unitStr.uppercased())
    }

    private mutating func advance() {
        position = input.index(after: position)
    }

    private func peekNext() -> Character? {
        let next = input.index(after: position)
        guard next < endIndex else { return nil }
        return input[next]
    }
}
