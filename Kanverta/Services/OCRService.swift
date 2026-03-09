import Vision
import CoreGraphics
import OSLog

// MARK: - OCR Data Types

struct OCRResult: Identifiable, Sendable {
    let id = UUID()
    let text: String
    let boundingBox: CGRect
    let confidence: Float
}

struct ExtractedValue: Identifiable, Sendable {
    let id = UUID()
    let rawText: String
    let numericValue: Double
    let detectedUnit: String?
    let boundingBox: CGRect
    let confidence: Float

    var category: ValueCategory {
        guard let unit = detectedUnit else { return .plainNumber }
        let lower = unit.lowercased()
        if Self.currencySymbols.contains(unit) || Self.recognizedCurrencyCodes.contains(unit.uppercased()) {
            return .currency
        }
        if Self.unitSymbols.contains(lower) {
            return .unit
        }
        return .plainNumber
    }

    enum ValueCategory {
        case currency, unit, plainNumber
    }

    private static let currencySymbols: Set<String> = ["$", "€", "£", "¥", "₹", "₩", "₺", "₱", "₫", "₴", "₸", "₼", "₾", "₦", "₪", "﷼", "₡", "₲"]
    static let recognizedCurrencyCodes: Set<String> = [
        "USD", "EUR", "GBP", "JPY", "INR", "CNY", "KRW", "AUD", "CAD",
        "CHF", "HKD", "SGD", "SEK", "NOK", "DKK", "NZD", "MXN", "BRL",
        "ZAR", "THB", "TWD", "PHP", "MYR", "IDR", "VND", "AED", "SAR",
        "TRY", "PLN", "CZK", "HUF", "ISK", "BGN", "RON", "ILS", "RUB",
        "UAH", "EGP", "NGN", "KES", "GHS", "TZS", "PKR", "BDT", "LKR",
        "NPR", "KZT", "GEL", "ARS", "COP", "PEN", "CLP", "UYU", "CRC",
        "DOP", "GTQ", "JMD", "TTD", "QAR", "KWD", "BHD", "OMR", "JOD",
        "IQD", "LBP", "MAD", "TND", "RSD", "BAM", "ALL", "MKD", "MDL",
        "AMD", "AZN", "KGS", "UZS", "MNT", "KHR", "LAK", "MMK", "FJD",
        "PGK", "WST", "TOP"
    ]
    private static let unitSymbols: Set<String> = [
        "kg", "lb", "lbs", "oz", "g", "mg", "t",
        "km", "mi", "ft", "cm", "mm", "m", "in", "yd",
        "°c", "°f", "℃", "℉",
        "ml", "l", "gal", "qt", "pt", "fl oz",
        "km/h", "mph", "m/s",
        "km²", "m²", "ft²", "mi²", "ha", "acre"
    ]
}

// MARK: - Protocol

protocol OCRServiceProtocol: Sendable {
    func recognizeText(in image: CGImage) async throws -> [OCRResult]
    func extractConvertibleValues(from results: [OCRResult]) -> [ExtractedValue]
}

// MARK: - Implementation

final class OCRService: OCRServiceProtocol {

    private static let supportedLanguages = [
        "en", "ja", "zh-Hans", "zh-Hant", "ko", "fr", "de", "es", "it"
    ]

    // Regex for numbers with optional currency/unit prefix or suffix
    // Matches: $1,234.56  €100  1.234,56 kg  72°F  100USD  etc.
    private static let valuePattern: String = {
        let currencyPrefix = #"[\$€£¥₹]"#
        let number = #"[\d][\d.,]*[\d]|[\d]+"#
        let degree = #"°[CcFf]|℃|℉"#
        let currencyCode = #"[A-Z]{3}"#
        let unitSuffix = #"(?:kg|lbs?|oz|g|mg|km|mi|ft|cm|mm|yd|in|ml|[Ll]|gal|qt|pt|fl\s?oz|km/h|mph|m/s|km²|m²|ft²|mi²|ha|acres?|m|t)"#

        return #"(?:(?:\#(currencyPrefix))\s*(?:\#(number)))|(?:(?:\#(number))\s*(?:\#(degree)|\#(currencyCode)|\#(unitSuffix))(?:\b|$))|(?:\#(number))"#
    }()

    private static let compiledRegex: NSRegularExpression? = {
        try? NSRegularExpression(pattern: valuePattern, options: [])
    }()

    func recognizeText(in image: CGImage) async throws -> [OCRResult] {
        try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    Logger.camera.error("OCR failed: \(error.localizedDescription)")
                    continuation.resume(throwing: AppError.ocrFailed(error.localizedDescription))
                    return
                }

                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: [])
                    return
                }

                let results = observations.compactMap { observation -> OCRResult? in
                    guard let candidate = observation.topCandidates(1).first else { return nil }
                    return OCRResult(
                        text: candidate.string,
                        boundingBox: observation.boundingBox,
                        confidence: candidate.confidence
                    )
                }

                continuation.resume(returning: results)
            }

            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = Self.supportedLanguages

            let handler = VNImageRequestHandler(cgImage: image, options: [:])
            do {
                try handler.perform([request])
            } catch {
                Logger.camera.error("Vision request failed: \(error.localizedDescription)")
                continuation.resume(throwing: AppError.ocrFailed(error.localizedDescription))
            }
        }
    }

    func extractConvertibleValues(from results: [OCRResult]) -> [ExtractedValue] {
        guard let regex = Self.compiledRegex else { return [] }

        var extractedValues: [ExtractedValue] = []

        for result in results {
            let text = result.text
            let nsRange = NSRange(text.startIndex..., in: text)
            let matches = regex.matches(in: text, options: [], range: nsRange)

            for match in matches {
                guard let range = Range(match.range, in: text) else { continue }
                let matchedText = String(text[range])

                guard let parsed = parseValue(from: matchedText) else { continue }

                // Approximate sub-bounding box based on character position within the full text
                let fractionStart = CGFloat(text.distance(from: text.startIndex, to: range.lowerBound))
                    / CGFloat(max(text.count, 1))
                let fractionLength = CGFloat(text.distance(from: range.lowerBound, to: range.upperBound))
                    / CGFloat(max(text.count, 1))

                let subBox = CGRect(
                    x: result.boundingBox.origin.x + result.boundingBox.width * fractionStart,
                    y: result.boundingBox.origin.y,
                    width: result.boundingBox.width * fractionLength,
                    height: result.boundingBox.height
                )

                extractedValues.append(ExtractedValue(
                    rawText: matchedText,
                    numericValue: parsed.value,
                    detectedUnit: parsed.unit,
                    boundingBox: subBox,
                    confidence: result.confidence
                ))
            }
        }

        return extractedValues
    }

    // MARK: - Private Helpers

    private func parseValue(from text: String) -> (value: Double, unit: String?)? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)

        // Check for currency prefix
        let currencyPrefixes: [(String, String)] = [
            ("$", "USD"), ("€", "EUR"), ("£", "GBP"), ("¥", "JPY"), ("₹", "INR")
        ]
        for (symbol, code) in currencyPrefixes {
            if trimmed.hasPrefix(symbol) {
                let numberPart = String(trimmed.dropFirst(symbol.count)).trimmingCharacters(in: .whitespaces)
                if let value = parseNumber(numberPart) {
                    return (value, code)
                }
            }
        }

        // Check for degree symbols
        let degreePatterns: [(String, String)] = [
            ("°C", "°C"), ("°c", "°C"), ("℃", "°C"),
            ("°F", "°F"), ("°f", "°F"), ("℉", "°F")
        ]
        for (suffix, unit) in degreePatterns {
            if trimmed.hasSuffix(suffix) {
                let numberPart = String(trimmed.dropLast(suffix.count)).trimmingCharacters(in: .whitespaces)
                if let value = parseNumber(numberPart) {
                    return (value, unit)
                }
            }
        }

        // Check for unit suffix
        let unitSuffixes = [
            "km/h", "mph", "m/s", "fl oz",
            "km²", "m²", "ft²", "mi²",
            "lbs", "lb", "kg", "oz", "mg", "km", "mi", "ft",
            "cm", "mm", "yd", "in", "ml", "gal", "qt", "pt",
            "ha", "acres", "acre", "g", "m", "L", "l", "t"
        ]
        for unit in unitSuffixes {
            if trimmed.lowercased().hasSuffix(unit.lowercased()) {
                let numberPart = String(trimmed.dropLast(unit.count)).trimmingCharacters(in: .whitespaces)
                if let value = parseNumber(numberPart) {
                    return (value, unit.lowercased())
                }
            }
        }

        // Check for 3-letter currency code suffix (uppercase)
        let upperTrimmed = trimmed
        if upperTrimmed.count > 3 {
            let suffix = String(upperTrimmed.suffix(3))
            if suffix == suffix.uppercased(),
               suffix.allSatisfy({ $0.isUppercase }) {
                let codes = ExtractedValue.recognizedCurrencyCodes
                if codes.contains(suffix) {
                    let numberPart = String(upperTrimmed.dropLast(3)).trimmingCharacters(in: .whitespaces)
                    if let value = parseNumber(numberPart) {
                        return (value, suffix)
                    }
                }
            }
        }

        // Plain number
        if let value = parseNumber(trimmed) {
            return (value, nil)
        }

        return nil
    }

    /// Parses number strings in both `1,234.56` and `1.234,56` formats.
    private func parseNumber(_ string: String) -> Double? {
        let cleaned = string.trimmingCharacters(in: .whitespaces)
        guard !cleaned.isEmpty else { return nil }

        // Determine format by last separator
        let lastComma = cleaned.lastIndex(of: ",")
        let lastDot = cleaned.lastIndex(of: ".")

        var normalized = cleaned

        if let lc = lastComma, let ld = lastDot {
            if lc > ld {
                // Format: 1.234,56 (European)
                normalized = cleaned.replacingOccurrences(of: ".", with: "")
                    .replacingOccurrences(of: ",", with: ".")
            } else {
                // Format: 1,234.56 (US)
                normalized = cleaned.replacingOccurrences(of: ",", with: "")
            }
        } else if lastComma != nil {
            // Could be "1,234" (thousands) or "1,5" (decimal)
            let parts = cleaned.split(separator: ",")
            if parts.count == 2, parts[1].count == 3 {
                // Thousands separator
                normalized = cleaned.replacingOccurrences(of: ",", with: "")
            } else {
                // Decimal separator
                normalized = cleaned.replacingOccurrences(of: ",", with: ".")
            }
        }

        return Double(normalized)
    }
}
