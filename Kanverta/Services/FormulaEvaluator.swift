import Foundation

/// Runs the FormulaParser pipeline for single-currency arithmetic.
///
/// The currency comes from the picker, so the expression never contains units.
/// `Evaluator` takes its pure-arithmetic path in that case and never calls the
/// conversion provider — which is why the no-op below is sufficient and no
/// adapter to `CurrencyService` is needed.
enum FormulaEvaluator {

    private struct NoOpProvider: ConversionProvider {
        func convert(value: Double, fromUnit: String, toUnit: String) async throws -> Double {
            // Unreachable for unit-free expressions. Throwing rather than
            // returning a made-up number means a future change that does put
            // units in the expression fails loudly instead of silently
            // producing a wrong conversion.
            throw FormulaError.conversionFailed("Units are not supported in keypad input")
        }
    }

    /// - Throws: `FormulaError`. `divisionByZero` is worth surfacing to the
    ///   user; the rest generally mean the expression is unfinished.
    static func evaluate(_ expression: String) async throws -> Double {
        var tokenizer = Tokenizer(input: expression)
        let tokens = try tokenizer.tokenize()
        var parser = Parser(tokens: tokens)
        let ast = try parser.parse()
        var evaluator = Evaluator(provider: NoOpProvider())
        return try await evaluator.evaluate(node: ast, expression: expression).value
    }
}
