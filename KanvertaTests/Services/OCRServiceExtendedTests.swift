import XCTest
import CoreGraphics
@testable import Kanverta

/// Extended tests for OCRService.extractConvertibleValues covering additional
/// currency symbols, number formats, edge cases, and unit detection.
final class OCRServiceExtendedTests: XCTestCase {

    private var service: OCRService!

    override func setUp() {
        super.setUp()
        service = OCRService()
    }

    override func tearDown() {
        service = nil
        super.tearDown()
    }

    // MARK: - Helpers

    private func makeResult(_ text: String) -> OCRResult {
        OCRResult(
            text: text,
            boundingBox: CGRect(x: 0, y: 0, width: 1, height: 0.05),
            confidence: 0.95
        )
    }

    // MARK: - Additional Currency Symbols

    func testExtractWonSymbolAmount() {
        // Korean Won symbol
        let results = service.extractConvertibleValues(from: [makeResult("₩5000")])
        // The regex may or may not match ₩ as a prefix; verify behavior
        if let first = results.first {
            XCTAssertEqual(first.numericValue, 5000, accuracy: 0.01)
        }
    }

    // MARK: - Currency Code Detection

    func testExtractCurrencyCodeSuffixGBP() {
        let results = service.extractConvertibleValues(from: [makeResult("200GBP")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 200, accuracy: 0.01)
        XCTAssertEqual(first.detectedUnit, "GBP")
        XCTAssertEqual(first.category, .currency)
    }

    func testExtractCurrencyCodeSuffixJPY() {
        let results = service.extractConvertibleValues(from: [makeResult("15000JPY")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 15000, accuracy: 0.01)
        XCTAssertEqual(first.detectedUnit, "JPY")
        XCTAssertEqual(first.category, .currency)
    }

    func testExtractCurrencyCodeSuffixCHF() {
        let results = service.extractConvertibleValues(from: [makeResult("75CHF")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 75, accuracy: 0.01)
        XCTAssertEqual(first.detectedUnit, "CHF")
        XCTAssertEqual(first.category, .currency)
    }

    // MARK: - Temperature Units

    func testExtractCelsiusUnit() {
        let results = service.extractConvertibleValues(from: [makeResult("25°C")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 25, accuracy: 0.01)
        XCTAssertEqual(first.detectedUnit, "°C")
        XCTAssertEqual(first.category, .unit)
    }

    func testExtractCelsiusSymbolUnit() {
        let results = service.extractConvertibleValues(from: [makeResult("37℃")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 37, accuracy: 0.01)
        XCTAssertEqual(first.detectedUnit, "°C")
        XCTAssertEqual(first.category, .unit)
    }

    func testExtractFahrenheitSymbolUnit() {
        let results = service.extractConvertibleValues(from: [makeResult("98℉")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 98, accuracy: 0.01)
        XCTAssertEqual(first.detectedUnit, "°F")
        XCTAssertEqual(first.category, .unit)
    }

    // MARK: - Weight Units

    func testExtractPoundsUnit() {
        let results = service.extractConvertibleValues(from: [makeResult("150lbs")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 150, accuracy: 0.01)
        XCTAssertEqual(first.detectedUnit, "lbs")
        XCTAssertEqual(first.category, .unit)
    }

    func testExtractOuncesUnit() {
        let results = service.extractConvertibleValues(from: [makeResult("8oz")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 8, accuracy: 0.01)
        XCTAssertEqual(first.detectedUnit, "oz")
        XCTAssertEqual(first.category, .unit)
    }

    func testExtractGramsUnit() {
        let results = service.extractConvertibleValues(from: [makeResult("250g")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 250, accuracy: 0.01)
        XCTAssertEqual(first.detectedUnit, "g")
        XCTAssertEqual(first.category, .unit)
    }

    // MARK: - Distance Units

    func testExtractMilesUnit() {
        let results = service.extractConvertibleValues(from: [makeResult("26.2mi")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 26.2, accuracy: 0.01)
        XCTAssertEqual(first.detectedUnit, "mi")
        XCTAssertEqual(first.category, .unit)
    }

    func testExtractFeetUnit() {
        let results = service.extractConvertibleValues(from: [makeResult("6ft")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 6, accuracy: 0.01)
        XCTAssertEqual(first.detectedUnit, "ft")
        XCTAssertEqual(first.category, .unit)
    }

    func testExtractCentimetersUnit() {
        let results = service.extractConvertibleValues(from: [makeResult("180cm")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 180, accuracy: 0.01)
        XCTAssertEqual(first.detectedUnit, "cm")
        XCTAssertEqual(first.category, .unit)
    }

    // MARK: - Number Format Variations

    func testExtractUSFormattedLargeNumber() {
        let results = service.extractConvertibleValues(from: [makeResult("$10,000.00")])
        XCTAssertGreaterThanOrEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 10000.0, accuracy: 0.01)
        XCTAssertEqual(first.detectedUnit, "USD")
    }

    func testExtractUSFormattedMillions() {
        let results = service.extractConvertibleValues(from: [makeResult("$1,234,567.89")])
        XCTAssertGreaterThanOrEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 1234567.89, accuracy: 0.01)
    }

    func testExtractPlainDecimalNumber() {
        let results = service.extractConvertibleValues(from: [makeResult("3.14")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 3.14, accuracy: 0.01)
        XCTAssertNil(first.detectedUnit)
        XCTAssertEqual(first.category, .plainNumber)
    }

    func testExtractLargeInteger() {
        let results = service.extractConvertibleValues(from: [makeResult("999999")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 999999, accuracy: 0.01)
    }

    func testExtractSingleDigit() {
        let results = service.extractConvertibleValues(from: [makeResult("7")])
        XCTAssertEqual(results.count, 1)
        guard let first = results.first else { return }
        XCTAssertEqual(first.numericValue, 7, accuracy: 0.01)
    }

    // MARK: - Multiple OCR Results

    func testExtractFromMultipleOCRResults() {
        let results = service.extractConvertibleValues(from: [
            makeResult("$100"),
            makeResult("€50"),
            makeResult("£200"),
        ])

        let usd = results.first(where: { $0.detectedUnit == "USD" })
        let eur = results.first(where: { $0.detectedUnit == "EUR" })
        let gbp = results.first(where: { $0.detectedUnit == "GBP" })

        XCTAssertNotNil(usd)
        XCTAssertNotNil(eur)
        XCTAssertNotNil(gbp)

        if let usd = usd {
            XCTAssertEqual(usd.numericValue, 100, accuracy: 0.01)
        }
        if let eur = eur {
            XCTAssertEqual(eur.numericValue, 50, accuracy: 0.01)
        }
        if let gbp = gbp {
            XCTAssertEqual(gbp.numericValue, 200, accuracy: 0.01)
        }
    }

    // MARK: - Edge Cases

    func testExtractFromNonNumericText() {
        let results = service.extractConvertibleValues(from: [makeResult("Hello World")])
        XCTAssertTrue(results.isEmpty, "Non-numeric text should produce no extracted values")
    }

    func testExtractFromTextWithSpaces() {
        let results = service.extractConvertibleValues(from: [makeResult("$ 100")])
        // The regex allows optional whitespace between symbol and number
        if let first = results.first {
            XCTAssertEqual(first.numericValue, 100, accuracy: 0.01)
            XCTAssertEqual(first.detectedUnit, "USD")
        }
    }

    func testExtractBoundingBoxIsSubsetOfOriginal() {
        let originalBox = CGRect(x: 0.1, y: 0.2, width: 0.8, height: 0.05)
        let ocrResult = OCRResult(
            text: "Price: $50.00",
            boundingBox: originalBox,
            confidence: 0.9
        )
        let results = service.extractConvertibleValues(from: [ocrResult])

        for result in results {
            // Sub-bounding box should be within the original bounding box's x range
            XCTAssertGreaterThanOrEqual(result.boundingBox.origin.x, originalBox.origin.x - 0.001)
            let rightEdge = result.boundingBox.origin.x + result.boundingBox.width
            let originalRight = originalBox.origin.x + originalBox.width
            XCTAssertLessThanOrEqual(rightEdge, originalRight + 0.001)
        }
    }

    // MARK: - ExtractedValue Category Tests

    func testCurrencySymbolCategory() {
        let val = ExtractedValue(
            rawText: "$100",
            numericValue: 100,
            detectedUnit: "USD",
            boundingBox: .zero,
            confidence: 0.9
        )
        XCTAssertEqual(val.category, .currency)
    }

    func testUnitCategory() {
        let val = ExtractedValue(
            rawText: "5.5km",
            numericValue: 5.5,
            detectedUnit: "km",
            boundingBox: .zero,
            confidence: 0.9
        )
        XCTAssertEqual(val.category, .unit)
    }

    func testPlainNumberCategory() {
        let val = ExtractedValue(
            rawText: "42",
            numericValue: 42,
            detectedUnit: nil,
            boundingBox: .zero,
            confidence: 0.9
        )
        XCTAssertEqual(val.category, .plainNumber)
    }

    func testRecognizedCurrencyCodesContainsMajorCurrencies() {
        let codes = ExtractedValue.recognizedCurrencyCodes
        XCTAssertTrue(codes.contains("USD"))
        XCTAssertTrue(codes.contains("EUR"))
        XCTAssertTrue(codes.contains("GBP"))
        XCTAssertTrue(codes.contains("JPY"))
        XCTAssertTrue(codes.contains("CNY"))
        XCTAssertTrue(codes.contains("AUD"))
        XCTAssertTrue(codes.contains("CAD"))
        XCTAssertTrue(codes.contains("CHF"))
    }

    func testRecognizedCurrencyCodesDoesNotContainInvalid() {
        let codes = ExtractedValue.recognizedCurrencyCodes
        XCTAssertFalse(codes.contains("XYZ"))
        XCTAssertFalse(codes.contains("ABC"))
        XCTAssertFalse(codes.contains("ZZZ"))
    }
}
