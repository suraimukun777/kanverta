import Foundation

/// Cached formatters are accessed from MainActor (UI rendering).
/// `formatDecimal` creates its own formatter per-call and is safe from any context.
enum NumberFormattingHelper {

    // MARK: - Amount Formatting

    /// Format a currency amount with grouping separators, respecting zero-decimal currencies.
    static func formatAmount(_ value: Double, currencyCode: String) -> String {
        let isZeroDecimal = AppConstants.Currency.zeroDecimalCurrencies.contains(currencyCode)
        let formatter = isZeroDecimal ? amountFormatter0 : amountFormatter2
        return formatter.string(from: NSNumber(value: value))
            ?? String(format: isZeroDecimal ? "%.0f" : "%.2f", value)
    }

    /// Format a raw amount without grouping separators, respecting zero-decimal currencies.
    static func formatRawAmount(_ value: Double, currencyCode: String) -> String {
        let decimals = AppConstants.Currency.zeroDecimalCurrencies.contains(currencyCode) ? 0 : 2
        return String(format: "%.\(decimals)f", value)
    }

    /// A computed amount written into the input field: a formula's value
    /// after "=", or a price read by the camera.
    ///
    /// Rounded like `formatRawAmount`, except crypto and metals keep 8
    /// decimals (2 would turn `0.001×3` BTC into 0). Trailing zeros are
    /// dropped so `100+5` reads `105`, not `105.00` — the user may keep
    /// typing digits onto it.
    static func formatAmountForInput(_ value: Double, currencyCode: String) -> String {
        let decimals: Int
        if AppConstants.Currency.zeroDecimalCurrencies.contains(currencyCode) {
            decimals = 0
        } else if CurrencyService.specialCodes.contains(currencyCode) {
            decimals = AppConstants.Currency.specialCodeFormulaDecimals
        } else {
            decimals = 2
        }
        var text = String(format: "%.\(decimals)f", value)
        if text.contains(".") {
            while text.hasSuffix("0") { text.removeLast() }
            if text.hasSuffix(".") { text.removeLast() }
        }
        return text
    }

    // MARK: - Rate Formatting

    /// Format an exchange rate with adaptive precision based on magnitude.
    static func formatRate(_ rate: Double) -> String {
        let formatter: NumberFormatter
        if rate >= 1 {
            formatter = rateFormatterHigh
        } else if rate >= 0.01 {
            formatter = rateFormatterMid
        } else {
            formatter = rateFormatterLow
        }
        return formatter.string(from: NSNumber(value: rate)) ?? String(rate)
    }

    // MARK: - General Formatting

    /// Format a value with grouping separators and specified decimal places.
    static func formatDecimal(_ value: Double, maxDecimals: Int = AppConstants.Limits.defaultDecimalPlaces) -> String {
        let formatter: NumberFormatter
        switch maxDecimals {
        case 0:
            formatter = amountFormatter0
        case 2:
            formatter = decimalFormatter2
        case 4:
            formatter = decimalFormatter4
        case 6:
            formatter = decimalFormatter6
        default:
            // Fallback for uncommon decimal counts — allocate a one-off formatter
            let f = NumberFormatter()
            f.numberStyle = .decimal
            f.minimumFractionDigits = 0
            f.maximumFractionDigits = maxDecimals
            return f.string(from: NSNumber(value: value)) ?? "\(value)"
        }
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    /// Format the integer part of a string with grouping separators, preserving in-progress decimal input.
    static func formatInputDisplay(_ text: String) -> String {
        guard !text.isEmpty else { return "0" }
        guard let value = Double(text) else { return text }

        let hasDecimal = text.contains(".")
        if hasDecimal {
            let parts = text.split(separator: ".", maxSplits: 1)
            let integerPart = parts.first.map(String.init) ?? "0"
            let decimalPart = parts.count > 1 ? String(parts[1]) : ""

            if let intValue = Int64(integerPart) {
                let formatted = groupingFormatter.string(from: NSNumber(value: intValue)) ?? integerPart
                return formatted + "." + decimalPart
            }
            return text
        } else {
            return amountFormatter0.string(from: NSNumber(value: value)) ?? text
        }
    }

    // MARK: - Number Parsing

    /// Parses OCR/DataScanner transcript text into a `Double`, disambiguating
    /// US notation (`1,234.56`) from EU notation (`1.234,56`) by the relative
    /// position of the last comma and last dot. A separator that repeats
    /// two or more times (e.g. `1,234,567` or `1.234.567`) is treated as
    /// grouping, since a decimal point can occur at most once. A single
    /// comma or single dot remains genuinely ambiguous and falls back to
    /// the existing grouping-vs-decimal heuristic.
    ///
    /// Originally extracted from `CameraFullScreenView.parseNumber` (was a
    /// `private func` on the view, so it could not be unit tested).
    ///
    /// - Parameter currencyCode: The currency the scanned price is in. For a
    ///   zero-decimal currency (JPY, KRW, …) a lone separator followed by
    ///   exactly three digits can only be grouping, so `¥1.234` reads as 1234
    ///   instead of 1.234. Other currencies, and `nil`, keep the ambiguous
    ///   single-separator heuristic below unchanged.
    static func parseNumber(_ string: String, currencyCode: String? = nil) -> Double? {
        // Strip all non-numeric characters except digits, commas, dots, spaces.
        //
        // Space-like separators are removed regardless of which Unicode space
        // they are: French and other locales group thousands with U+00A0 or
        // U+202F, not the ASCII space.
        //
        // Newlines are deliberately kept so they survive into `Double(_:)` and
        // make it fail. A multi-line transcript is not a single number, and
        // joining its lines would turn an ambiguous blob into a confidently
        // wrong value — "1,234\n56" would read as 1.23456. Returning nil makes
        // the tap a no-op instead, which is the safer failure.
        // Surrounding newlines carry no such ambiguity, so they are trimmed first.
        let cleaned = string.replacingOccurrences(
            of: #"[^\d,.\s]"#, with: "", options: .regularExpression
        )
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .filter { !$0.isWhitespace || $0.isNewline }
        guard !cleaned.isEmpty, cleaned.contains(where: { $0.isNumber }) else { return nil }

        let commaCount = cleaned.filter { $0 == "," }.count
        let dotCount = cleaned.filter { $0 == "." }.count
        var normalized = cleaned

        if let currencyCode,
           AppConstants.Currency.zeroDecimalCurrencies.contains(currencyCode),
           commaCount + dotCount == 1,
           let separator = cleaned.firstIndex(where: { $0 == "," || $0 == "." }),
           // A digit must precede the separator: ".234" is a scan that lost
           // its leading digit, and reading it as 234 would be a believable
           // wrong price.
           separator != cleaned.startIndex,
           cleaned[cleaned.index(after: separator)...].count == 3,
           cleaned[cleaned.index(after: separator)...].allSatisfy(\.isNumber) {
            return Double(cleaned.filter { $0 != "," && $0 != "." })
        }

        if commaCount > 0 && dotCount > 0 {
            // Both present: whichever comes last is the decimal separator.
            let lastComma = cleaned.lastIndex(of: ",")!
            let lastDot = cleaned.lastIndex(of: ".")!
            normalized = lastComma > lastDot
                ? cleaned.replacingOccurrences(of: ".", with: "")
                    .replacingOccurrences(of: ",", with: ".")   // European: 1.234,56
                : cleaned.replacingOccurrences(of: ",", with: "")  // US: 1,234.56
        } else if commaCount >= 2 {
            // A decimal separator occurs at most once, so repeated commas
            // are unambiguously grouping (1,234,567 / Indian 12,34,567).
            normalized = cleaned.replacingOccurrences(of: ",", with: "")
        } else if dotCount >= 2 {
            // Same reasoning for dot-grouped European notation (1.234.567).
            normalized = cleaned.replacingOccurrences(of: ".", with: "")
        } else if commaCount == 1 {
            // Genuinely ambiguous: "1,234" is 1234 in the US and 1.234 in
            // Europe. Keep the existing heuristic — three trailing digits
            // reads as grouping, anything else as a decimal comma.
            let parts = cleaned.split(separator: ",")
            normalized = (parts.count == 2 && parts[1].count == 3)
                ? cleaned.replacingOccurrences(of: ",", with: "")
                : cleaned.replacingOccurrences(of: ",", with: ".")
        }

        return Double(normalized)
    }

    // MARK: - Cached Formatters

    private static let amountFormatter0: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 0
        return f
    }()

    private static let amountFormatter2: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f
    }()

    private static let groupingFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f
    }()

    private static let rateFormatterHigh: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 4
        return f
    }()

    private static let rateFormatterMid: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 4
        f.maximumFractionDigits = 4
        return f
    }()

    private static let rateFormatterLow: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 6
        f.maximumFractionDigits = 6
        return f
    }()

    private static let decimalFormatter2: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 2
        return f
    }()

    private static let decimalFormatter4: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 4
        return f
    }()

    private static let decimalFormatter6: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 6
        return f
    }()
}
