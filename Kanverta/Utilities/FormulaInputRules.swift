import Foundation

/// A key on the conversion keypad.
///
/// Lives here rather than in `NumberPadView` so `FormulaInputRules` can take it
/// as a parameter and be tested without going through the view.
enum NumberKey: Hashable {
    case digit(String)
    case decimal
    case backspace
    case op(Operator)
    /// Commits the expression. Evaluation belongs to the caller
    /// (`NumberPadView.onCommit`), so `apply` leaves the text alone.
    case equals
}

/// Applies keypad input to the expression string.
///
/// The rules keep the string in a state the parser can always handle: either a
/// complete expression or one that is merely unfinished. Malformed input — a
/// leading operator, two operators in a row, two dots in one number — is
/// prevented at the keypad instead of being reported afterwards. That is how
/// calculators behave, and it means a half-typed expression never produces an
/// error message.
enum FormulaInputRules {

    // MARK: - Applying a key

    /// Applies a keypad key to the current text.
    ///
    /// Every case but backspace only takes effect if the result is still
    /// something `isValidExpression` accepts; otherwise the text is left as-is.
    /// That is what makes `isValidExpression`'s doc comment true instead of
    /// aspirational. Backspace is exempt — deleting must always work, since
    /// shrinking is how a user escapes any state, including one this module
    /// never produced (e.g. text set by OCR).
    static func apply(_ key: NumberKey, to text: String) -> String {
        switch key {
        case .digit(let digit):
            return applyIfValid(text + digit, keeping: text)
        case .decimal:
            return applyIfValid(applyDecimal(to: text), keeping: text)
        case .backspace:
            return text.isEmpty ? text : String(text.dropLast())
        case .op(let op):
            return applyIfValid(applyOperator(op, to: text), keeping: text)
        case .equals:
            return text
        }
    }

    private static func applyIfValid(_ candidate: String, keeping text: String) -> String {
        isValidExpression(candidate) ? candidate : text
    }

    // MARK: - Inspecting

    static func containsOperator(_ text: String) -> Bool {
        text.contains(where: isOperatorCharacter)
    }

    /// The numbers between the operators. A trailing operator yields a trailing
    /// empty segment, which is how "unfinished" is represented.
    static func numberSegments(of text: String) -> [String] {
        var segments: [String] = []
        var current = ""
        for character in text {
            if isOperatorCharacter(character) {
                segments.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        segments.append(current)
        return segments
    }

    /// Whether the string is something this keypad could have produced.
    ///
    /// An unfinished expression ("120+") is valid — the user is still typing.
    /// Only shapes the keypad cannot produce are rejected.
    static func isValidExpression(_ text: String) -> Bool {
        if text.isEmpty { return true }
        // An expression (has an operator) shares the parser's own limit; a plain
        // amount keeps the tighter single-number limit it always had.
        let limit = containsOperator(text)
            ? AppConstants.FormulaParser.maxInputLength
            : AppConstants.Limits.maxInputLength
        guard text.count <= limit else { return false }
        guard text.allSatisfy({ isASCIIDigit($0) || $0 == "." || isOperatorCharacter($0) }) else {
            return false
        }
        if let first = text.first, isOperatorCharacter(first) { return false }

        var previousWasOperator = false
        for character in text {
            let isOperator = isOperatorCharacter(character)
            if isOperator && previousWasOperator { return false }
            previousWasOperator = isOperator
        }

        return numberSegments(of: text).allSatisfy { segment in
            segment.filter { $0 == "." }.count <= 1
                && segment.filter(isASCIIDigit).count <= AppConstants.FormulaParser.maxNumberDigits
        }
    }

    /// Rewrites the stored expression for display. The string handed to the
    /// tokenizer uses `*` `/` `-`; the screen shows `×` `÷` `−`.
    static func displayString(_ text: String) -> String {
        text
            .replacingOccurrences(of: Operator.multiply.rawValue, with: "×")
            .replacingOccurrences(of: Operator.divide.rawValue, with: "÷")
            .replacingOccurrences(of: Operator.subtract.rawValue, with: "−")
    }

    // MARK: - Private

    private static func isOperatorCharacter(_ character: Character) -> Bool {
        Operator(rawValue: String(character)) != nil
    }

    /// ASCII `0`-`9` only. `Character.isNumber` also accepts full-width digits,
    /// Arabic-Indic digits, and symbols like `½`/`Ⅳ` — none of which the keypad
    /// can type or `Double()` can parse, so they must not pass validation.
    private static func isASCIIDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }

    /// The number currently being edited: everything after the last operator.
    private static func currentNumberSegment(of text: String) -> String {
        numberSegments(of: text).last ?? ""
    }

    private static func applyDecimal(to text: String) -> String {
        let current = currentNumberSegment(of: text)
        if current.contains(".") { return text }
        // "." alone reads as 0.something, and so does "120+." — insert the zero
        // so the tokenizer never sees a bare dot.
        return current.isEmpty ? text + "0." : text + "."
    }

    private static func applyOperator(_ op: Operator, to text: String) -> String {
        guard let last = text.last else { return text }  // leading operator: ignore
        if isOperatorCharacter(last) {
            return String(text.dropLast()) + op.rawValue  // replace, so typos self-correct
        }
        if last == "." {
            // Drop the dot rather than pad it with a zero: "1." and "1" are the
            // same number, and dropping shrinks the string instead of growing
            // it. Growing here (the old "1." + "+" -> "1.0+" behavior) added a
            // character to the segment at the exact moment the operator flips
            // the applicable length limit from the tight plain-number budget to
            // the looser expression budget — so a segment sitting right at the
            // plain limit could cross into "invalid once the operator is
            // removed again," trapping backspace in a state it could never
            // shrink out of. Shrinking instead means the segment can never end
            // up longer than what plain mode already allowed.
            return String(text.dropLast()) + op.rawValue  // "1." + "+" -> "1+"
        }
        return text + op.rawValue
    }
}
