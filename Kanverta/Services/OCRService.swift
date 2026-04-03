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
        if Self.currencySymbolSet.contains(unit) || Self.recognizedCurrencyCodes.contains(unit.uppercased()) {
            return .currency
        }
        if Self.unitSymbolSet.contains(lower) {
            return .unit
        }
        return .plainNumber
    }

    enum ValueCategory {
        case currency, unit, plainNumber
    }

    static let currencySymbolSet: Set<String> = ["$", "€", "£", "¥", "₹", "₩", "₺", "₱", "₫", "₴", "₸", "₼", "₾", "₦", "₪", "﷼", "₡", "₲"]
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
    static let unitSymbolSet: Set<String> = [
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
    func extractValues(from image: CGImage) async throws -> [ExtractedValue]
}

// MARK: - Implementation

final class OCRService: OCRServiceProtocol {

    private static let supportedLanguages = [
        "en", "ja", "zh-Hans", "zh-Hant", "ko", "fr", "de", "es", "it"
    ]

    // Regex for standalone numbers (with optional thousand separators and decimals)
    // Matches: 1234  1,234.56  1.234,56  12.50  0.99  etc.
    // Does NOT match: version numbers (1.0.0), IPs, numbers in words (iPhone14)
    private static let numberPattern = #"(?<!\w)(?<!\d\.)\d{1,3}(?:[,.\s]\d{3})+(?:[.,]\d{1,2})?(?!\.\d)(?!\w)|(?<!\w)(?<!\d\.)\d+(?:[.,]\d+)?(?!\.\d)(?!\w)"#

    private static let compiledRegex: NSRegularExpression? = {
        try? NSRegularExpression(pattern: numberPattern, options: [])
    }()

    // MARK: - Combined Recognition + Extraction (precise bounding boxes)

    /// Recognizes text and extracts values with precise per-match bounding boxes
    /// using VNRecognizedText.boundingBox(for:) API.
    func extractValues(from image: CGImage) async throws -> [ExtractedValue] {
        guard let regex = Self.compiledRegex else { return [] }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { [weak self] request, error in
                guard let self else {
                    continuation.resume(returning: [])
                    return
                }

                if let error {
                    Logger.camera.error("OCR failed: \(error.localizedDescription)")
                    continuation.resume(throwing: AppError.ocrFailed(error.localizedDescription))
                    return
                }

                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: [])
                    return
                }

                var values: [ExtractedValue] = []

                for observation in observations {
                    guard let candidate = observation.topCandidates(1).first else { continue }
                    // Skip low-confidence text (likely misrecognized characters)
                    guard candidate.confidence >= 0.3 else { continue }
                    let text = candidate.string
                    let nsRange = NSRange(text.startIndex..., in: text)
                    let matches = regex.matches(in: text, options: [], range: nsRange)

                    for match in matches {
                        guard let range = Range(match.range, in: text) else { continue }
                        let matchedText = String(text[range])
                        guard let numericValue = self.parseNumber(matchedText) else { continue }
                        // Skip trivially small numbers (likely noise)
                        guard numericValue >= 0.01 else { continue }
                        // Skip tiny bounding boxes (likely OCR noise)
                        let boxArea = observation.boundingBox.width * observation.boundingBox.height
                        guard boxArea >= 0.0005 else { continue }

                        // Use Vision's precise bounding box for the matched range
                        let boundingBox: CGRect
                        if let preciseBox = try? candidate.boundingBox(for: range) {
                            boundingBox = preciseBox.boundingBox
                        } else {
                            boundingBox = observation.boundingBox
                        }

                        values.append(ExtractedValue(
                            rawText: matchedText,
                            numericValue: numericValue,
                            detectedUnit: nil,
                            boundingBox: boundingBox,
                            confidence: candidate.confidence
                        ))
                    }
                }

                continuation.resume(returning: values)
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

    // MARK: - Legacy two-step methods (kept for backward compatibility / tests)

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
                guard let numericValue = parseNumber(matchedText), numericValue >= 0.01 else { continue }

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
                    numericValue: numericValue,
                    detectedUnit: nil,
                    boundingBox: subBox,
                    confidence: result.confidence
                ))
            }
        }

        return extractedValues
    }

    /// Parses number strings in `1,234.56`, `1.234,56`, and `1 234` formats.
    private func parseNumber(_ string: String) -> Double? {
        // Remove spaces used as thousand separators (e.g., "1 000" → "1000")
        let cleaned = string.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: " ", with: "")
        guard !cleaned.isEmpty else { return nil }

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
                // Thousands separator (e.g., 1,345 → 1345)
                normalized = cleaned.replacingOccurrences(of: ",", with: "")
            } else {
                // Decimal separator (e.g., 1,5 → 1.5)
                normalized = cleaned.replacingOccurrences(of: ",", with: ".")
            }
        }

        return Double(normalized)
    }
}
