import XCTest
@testable import Kanverta

/// Extended tests for ExportService covering CSV escaping, JSON structure details,
/// and edge cases in file generation.
final class ExportServiceExtendedTests: XCTestCase {

    // MARK: - Helper

    private func makeHistory(
        from: String = "USD",
        to: String = "JPY",
        fromValue: Double = 100,
        toValue: Double = 15000,
        rate: Double? = 150.0,
        source: ConversionSource = .manual
    ) -> ConversionHistory {
        ConversionHistory(
            categoryKey: "currency",
            from: from,
            to: to,
            fromValue: fromValue,
            toValue: toValue,
            exchangeRate: rate,
            source: source
        )
    }

    // MARK: - CSV Escaping

    func testExportCSVFieldCount() {
        let entry = makeHistory()
        let csv = ExportService.exportCSV(from: [entry])
        let lines = csv.split(separator: "\n")
        XCTAssertEqual(lines.count, 2)

        // Header should have 7 fields
        let headerFields = String(lines[0]).split(separator: ",", omittingEmptySubsequences: false)
        XCTAssertEqual(headerFields.count, 7)

        // Data row should have 7 fields
        let dataFields = String(lines[1]).split(separator: ",", omittingEmptySubsequences: false)
        XCTAssertEqual(dataFields.count, 7)
    }

    func testExportCSVDateFormat() {
        let entry = makeHistory()
        let csv = ExportService.exportCSV(from: [entry])
        let lines = csv.split(separator: "\n")
        let dataRow = String(lines[1])
        // ISO8601 date should contain 'T' separator
        XCTAssertTrue(dataRow.contains("T"), "Date should be in ISO8601 format")
    }

    func testExportCSVAllSources() {
        let sources: [ConversionSource] = [.manual, .camera, .formula, .widget, .tipCalc, .billSplit, .taxCalc]
        let entries = sources.map { source in
            makeHistory(source: source)
        }
        let csv = ExportService.exportCSV(from: entries)
        let lines = csv.split(separator: "\n")
        XCTAssertEqual(lines.count, 8, "Should have header + 7 data rows")

        for source in sources {
            XCTAssertTrue(csv.contains(source.rawValue),
                         "CSV should contain source '\(source.rawValue)'")
        }
    }

    func testExportCSVLargeDataset() {
        let entries = (0..<100).map { i in
            makeHistory(from: "USD", to: "JPY", fromValue: Double(i), toValue: Double(i) * 150.0)
        }
        let csv = ExportService.exportCSV(from: entries)
        let lines = csv.split(separator: "\n")
        XCTAssertEqual(lines.count, 101, "Should have header + 100 data rows")
    }

    func testExportCSVDecimalValues() {
        let entry = makeHistory(fromValue: 99.99, toValue: 14998.50, rate: 150.0)
        let csv = ExportService.exportCSV(from: [entry])
        XCTAssertTrue(csv.contains("99.99"))
        XCTAssertTrue(csv.contains("14998.5"))
    }

    // MARK: - JSON Structure

    func testExportJSONContainsAllRequiredFields() {
        let entry = makeHistory()
        let json = ExportService.exportJSON(from: [entry])

        XCTAssertTrue(json.contains("\"date\""))
        XCTAssertTrue(json.contains("\"fromCurrency\""))
        XCTAssertTrue(json.contains("\"toCurrency\""))
        XCTAssertTrue(json.contains("\"fromAmount\""))
        XCTAssertTrue(json.contains("\"toAmount\""))
        XCTAssertTrue(json.contains("\"rate\""))
        XCTAssertTrue(json.contains("\"source\""))
    }

    func testExportJSONCorrectTypes() throws {
        let entry = makeHistory()
        let json = ExportService.exportJSON(from: [entry])
        let data = try XCTUnwrap(json.data(using: .utf8))
        let parsed = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        XCTAssertEqual(parsed.count, 1)

        let item = parsed[0]
        XCTAssertTrue(item["date"] is String, "date should be String")
        XCTAssertTrue(item["fromCurrency"] is String, "fromCurrency should be String")
        XCTAssertTrue(item["toCurrency"] is String, "toCurrency should be String")
        XCTAssertTrue(item["fromAmount"] is NSNumber, "fromAmount should be Number")
        XCTAssertTrue(item["toAmount"] is NSNumber, "toAmount should be Number")
        XCTAssertTrue(item["source"] is String, "source should be String")
    }

    func testExportJSONSortedKeys() {
        let entry = makeHistory()
        let json = ExportService.exportJSON(from: [entry])

        // With sortedKeys, "date" should appear before "fromAmount" which should appear before "source"
        guard let datePos = json.range(of: "\"date\"")?.lowerBound,
              let fromAmountPos = json.range(of: "\"fromAmount\"")?.lowerBound,
              let sourcePos = json.range(of: "\"source\"")?.lowerBound else {
            XCTFail("Missing expected JSON keys")
            return
        }
        XCTAssertTrue(datePos < fromAmountPos, "Keys should be sorted: date before fromAmount")
        XCTAssertTrue(fromAmountPos < sourcePos, "Keys should be sorted: fromAmount before source")
    }

    func testExportJSONMultipleEntries() throws {
        let entries = [
            makeHistory(from: "USD", to: "JPY"),
            makeHistory(from: "EUR", to: "GBP"),
            makeHistory(from: "CHF", to: "AUD"),
        ]
        let json = ExportService.exportJSON(from: entries)
        let data = try XCTUnwrap(json.data(using: .utf8))
        let parsed = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        XCTAssertEqual(parsed.count, 3)
    }

    func testExportJSONWithNilRateOmitsRateKey() {
        let entry = makeHistory(rate: nil)
        let json = ExportService.exportJSON(from: [entry])
        // When rate is nil and using Encodable, the key should be absent
        XCTAssertFalse(json.contains("\"rate\""))
    }

    // MARK: - ExportFormat

    func testExportFormatRawValues() {
        XCTAssertEqual(ExportFormat.csv.rawValue, "csv")
        XCTAssertEqual(ExportFormat.json.rawValue, "json")
    }

    func testExportFormatIdentifiable() {
        let csv = ExportFormat.csv
        let json = ExportFormat.json
        XCTAssertNotEqual(csv.id, json.id)
    }

    // MARK: - File Generation Cleanup

    func testGenerateExportFileCSVContentIsReadable() throws {
        let entries = [
            makeHistory(from: "EUR", to: "USD", fromValue: 50, toValue: 54.25, rate: 1.085),
        ]
        guard let url = ExportService.generateExportFile(from: entries, format: .csv) else {
            XCTFail("Expected non-nil URL")
            return
        }
        defer { try? FileManager.default.removeItem(at: url) }

        let content = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(content.contains("EUR"))
        XCTAssertTrue(content.contains("USD"))
        XCTAssertTrue(content.contains("50.0"))
        XCTAssertTrue(content.contains("54.25"))
    }

    func testGenerateExportFileJSONContentIsValidJSON() throws {
        let entries = [makeHistory()]
        guard let url = ExportService.generateExportFile(from: entries, format: .json) else {
            XCTFail("Expected non-nil URL")
            return
        }
        defer { try? FileManager.default.removeItem(at: url) }

        let content = try String(contentsOf: url, encoding: .utf8)
        let data = try XCTUnwrap(content.data(using: .utf8))
        let parsed = try JSONSerialization.jsonObject(with: data)
        XCTAssertTrue(parsed is [[String: Any]], "File content should be valid JSON array")
    }

    func testGenerateExportFileEmptyHistoryCreatesValidFile() throws {
        guard let url = ExportService.generateExportFile(from: [], format: .csv) else {
            XCTFail("Expected non-nil URL")
            return
        }
        defer { try? FileManager.default.removeItem(at: url) }

        let content = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(content.hasPrefix("Date,From Currency"), "Empty history should still have header")
    }
}
