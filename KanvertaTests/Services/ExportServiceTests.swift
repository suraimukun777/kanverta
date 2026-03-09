import XCTest
@testable import Kanverta

final class ExportServiceTests: XCTestCase {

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

    // MARK: - CSV Export

    func testExportCSVHeader() {
        let csv = ExportService.exportCSV(from: [])
        XCTAssertTrue(csv.hasPrefix("Date,From Currency,To Currency,From Amount,To Amount,Rate,Source"))
    }

    func testExportCSVEmptyHistory() {
        let csv = ExportService.exportCSV(from: [])
        let lines = csv.split(separator: "\n")
        XCTAssertEqual(lines.count, 1, "Should only have header row")
    }

    func testExportCSVSingleEntry() {
        let entry = makeHistory()
        let csv = ExportService.exportCSV(from: [entry])
        let lines = csv.split(separator: "\n")
        XCTAssertEqual(lines.count, 2, "Should have header + 1 data row")

        let dataRow = String(lines[1])
        XCTAssertTrue(dataRow.contains("USD"))
        XCTAssertTrue(dataRow.contains("JPY"))
        XCTAssertTrue(dataRow.contains("100.0"))
        XCTAssertTrue(dataRow.contains("15000.0"))
        XCTAssertTrue(dataRow.contains("150.0"))
        XCTAssertTrue(dataRow.contains("manual"))
    }

    func testExportCSVMultipleEntries() {
        let entries = [
            makeHistory(from: "USD", to: "JPY"),
            makeHistory(from: "EUR", to: "GBP", fromValue: 50, toValue: 43, rate: 0.86),
        ]
        let csv = ExportService.exportCSV(from: entries)
        let lines = csv.split(separator: "\n")
        XCTAssertEqual(lines.count, 3, "Should have header + 2 data rows")
    }

    func testExportCSVWithDifferentSources() {
        let entries = [
            makeHistory(source: .camera),
            makeHistory(source: .formula),
        ]
        let csv = ExportService.exportCSV(from: entries)
        XCTAssertTrue(csv.contains("camera"))
        XCTAssertTrue(csv.contains("formula"))
    }

    func testExportCSVWithNilRate() {
        let entry = makeHistory(rate: nil)
        let csv = ExportService.exportCSV(from: [entry])
        let lines = csv.split(separator: "\n")
        let dataRow = String(lines[1])
        let fields = dataRow.split(separator: ",", omittingEmptySubsequences: false)
        // Rate field (index 5) should be empty
        XCTAssertEqual(fields.count, 7)
    }

    // MARK: - JSON Export

    func testExportJSONEmptyHistory() {
        let json = ExportService.exportJSON(from: [])
        XCTAssertEqual(json.trimmingCharacters(in: .whitespacesAndNewlines), "[\n\n]")
    }

    func testExportJSONSingleEntry() {
        let entry = makeHistory()
        let json = ExportService.exportJSON(from: [entry])
        XCTAssertTrue(json.contains("\"fromCurrency\" : \"USD\""))
        XCTAssertTrue(json.contains("\"toCurrency\" : \"JPY\""))
        XCTAssertTrue(json.contains("\"fromAmount\" : 100"))
        XCTAssertTrue(json.contains("\"toAmount\" : 15000"))
        XCTAssertTrue(json.contains("\"source\" : \"manual\""))
        XCTAssertTrue(json.contains("\"rate\" : 150"))
    }

    func testExportJSONIsValidJSON() {
        let entries = [
            makeHistory(),
            makeHistory(from: "EUR", to: "GBP"),
        ]
        let json = ExportService.exportJSON(from: entries)
        let data = json.data(using: .utf8)!
        let parsed = try? JSONSerialization.jsonObject(with: data, options: [])
        XCTAssertNotNil(parsed, "Output should be valid JSON")
        if let array = parsed as? [[String: Any]] {
            XCTAssertEqual(array.count, 2)
        } else {
            XCTFail("Expected JSON array")
        }
    }

    func testExportJSONWithNilRate() {
        let entry = makeHistory(rate: nil)
        let json = ExportService.exportJSON(from: [entry])
        XCTAssertFalse(json.contains("\"rate\""), "Rate key should be absent when nil")
    }

    func testExportJSONContainsDateField() {
        let entry = makeHistory()
        let json = ExportService.exportJSON(from: [entry])
        XCTAssertTrue(json.contains("\"date\""))
    }

    // MARK: - ExportFormat

    func testExportFormatCSVProperties() {
        let format = ExportFormat.csv
        XCTAssertEqual(format.fileExtension, "csv")
        XCTAssertEqual(format.mimeType, "text/csv")
        XCTAssertEqual(format.displayName, "CSV")
        XCTAssertEqual(format.id, "csv")
    }

    func testExportFormatJSONProperties() {
        let format = ExportFormat.json
        XCTAssertEqual(format.fileExtension, "json")
        XCTAssertEqual(format.mimeType, "application/json")
        XCTAssertEqual(format.displayName, "JSON")
        XCTAssertEqual(format.id, "json")
    }

    func testExportFormatAllCases() {
        XCTAssertEqual(ExportFormat.allCases.count, 2)
        XCTAssertTrue(ExportFormat.allCases.contains(.csv))
        XCTAssertTrue(ExportFormat.allCases.contains(.json))
    }

    // MARK: - File Generation

    func testGenerateExportFileCSV() {
        let entries = [makeHistory()]
        let url = ExportService.generateExportFile(from: entries, format: .csv)
        XCTAssertNotNil(url)
        if let url {
            XCTAssertTrue(url.lastPathComponent.hasSuffix(".csv"))
            XCTAssertTrue(url.lastPathComponent.hasPrefix("kanverta_history_"))
            // Clean up
            try? FileManager.default.removeItem(at: url)
        }
    }

    func testGenerateExportFileJSON() {
        let entries = [makeHistory()]
        let url = ExportService.generateExportFile(from: entries, format: .json)
        XCTAssertNotNil(url)
        if let url {
            XCTAssertTrue(url.lastPathComponent.hasSuffix(".json"))
            // Clean up
            try? FileManager.default.removeItem(at: url)
        }
    }

    func testGenerateExportFileContent() throws {
        let entries = [makeHistory()]
        let url = ExportService.generateExportFile(from: entries, format: .csv)
        XCTAssertNotNil(url)
        if let url {
            let content = try String(contentsOf: url, encoding: .utf8)
            XCTAssertTrue(content.contains("USD"))
            try? FileManager.default.removeItem(at: url)
        }
    }
}
