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
    /// position of the last comma and last dot.
    ///
    /// Extracted from `CameraFullScreenView.parseNumber` (was a `private
    /// func` on the view, so it could not be unit tested). Moved as-is —
    /// this function reads no `self` and its logic is unchanged.
    static func parseNumber(_ string: String) -> Double? {
        // Strip all non-numeric characters except digits, commas, dots, spaces
        let cleaned = string.replacingOccurrences(
            of: #"[^\d,.\s]"#, with: "", options: .regularExpression
        ).trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: " ", with: "")
        guard !cleaned.isEmpty, cleaned.contains(where: { $0.isNumber }) else { return nil }

        let lastComma = cleaned.lastIndex(of: ",")
        let lastDot = cleaned.lastIndex(of: ".")
        var normalized = cleaned

        if let lc = lastComma, let ld = lastDot {
            if lc > ld {
                // European: 1.234,56
                normalized = cleaned.replacingOccurrences(of: ".", with: "")
                    .replacingOccurrences(of: ",", with: ".")
            } else {
                // US: 1,234.56
                normalized = cleaned.replacingOccurrences(of: ",", with: "")
            }
        } else if lastComma != nil {
            let parts = cleaned.split(separator: ",")
            if parts.count == 2, parts[1].count == 3 {
                normalized = cleaned.replacingOccurrences(of: ",", with: "")
            } else {
                normalized = cleaned.replacingOccurrences(of: ",", with: ".")
            }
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
