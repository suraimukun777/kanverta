import Foundation
import OSLog

enum ExportFormat: String, CaseIterable, Identifiable {
    case csv
    case json

    var id: String { rawValue }

    var fileExtension: String { rawValue }

    var mimeType: String {
        switch self {
        case .csv: return "text/csv"
        case .json: return "application/json"
        }
    }

    var displayName: String {
        switch self {
        case .csv: return "CSV"
        case .json: return "JSON"
        }
    }
}

// MARK: - ExportService

enum ExportService {

    private static let logger = Logger.export

    // MARK: - CSV Export

    static func exportCSV(from history: [ConversionHistory]) -> String {
        var lines: [String] = []

        // Header
        lines.append("Date,From Currency,To Currency,From Amount,To Amount,Rate,Source")

        let dateFormatter = ISO8601DateFormatter()
        dateFormatter.formatOptions = [.withInternetDateTime]

        for entry in history {
            let date = dateFormatter.string(from: entry.timestamp)
            let rate = entry.exchangeRate.map { String($0) } ?? ""
            let source = entry.source.rawValue

            let row = [
                escapeCSV(date),
                escapeCSV(entry.fromUnitSymbol),
                escapeCSV(entry.toUnitSymbol),
                String(entry.fromValue),
                String(entry.toValue),
                rate,
                escapeCSV(source),
            ].joined(separator: ",")

            lines.append(row)
        }

        logger.info("Exported \(history.count) entries as CSV")
        return lines.joined(separator: "\n")
    }

    // MARK: - JSON Export

    private struct ExportEntry: Encodable {
        let date: String
        let fromCurrency: String
        let toCurrency: String
        let fromAmount: Double
        let toAmount: Double
        let rate: Double?
        let source: String
    }

    static func exportJSON(from history: [ConversionHistory]) -> String {
        let dateFormatter = ISO8601DateFormatter()
        dateFormatter.formatOptions = [.withInternetDateTime]

        let entries = history.map { entry in
            ExportEntry(
                date: dateFormatter.string(from: entry.timestamp),
                fromCurrency: entry.fromUnitSymbol,
                toCurrency: entry.toUnitSymbol,
                fromAmount: entry.fromValue,
                toAmount: entry.toValue,
                rate: entry.exchangeRate,
                source: entry.source.rawValue
            )
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        do {
            let data = try encoder.encode(entries)
            guard let jsonString = String(data: data, encoding: .utf8) else {
                logger.error("Failed to convert JSON data to string")
                return "[]"
            }
            logger.info("Exported \(history.count) entries as JSON")
            return jsonString
        } catch {
            logger.error("Failed to encode history to JSON: \(error.localizedDescription)")
            return "[]"
        }
    }

    // MARK: - File Generation

    static func generateExportFile(from history: [ConversionHistory], format: ExportFormat) -> URL? {
        let content: String
        switch format {
        case .csv:
            content = exportCSV(from: history)
        case .json:
            content = exportJSON(from: history)
        }

        let fileName = "kanverta_history_\(dateStamp()).\(format.fileExtension)"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)

        do {
            try content.write(to: tempURL, atomically: true, encoding: .utf8)
            logger.info("Export file created: \(fileName)")
            return tempURL
        } catch {
            logger.error("Failed to write export file: \(error.localizedDescription)")
            return nil
        }
    }

    // MARK: - Helpers

    private static func escapeCSV(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return value
    }

    private static let dateStampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        return formatter
    }()

    private static func dateStamp() -> String {
        dateStampFormatter.string(from: Date())
    }
}
