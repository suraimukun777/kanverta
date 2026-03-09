import SwiftData
import Foundation

enum ConversionSource: String, Codable {
    case manual, camera, formula, widget, tipCalc, billSplit, taxCalc
}

@Model
final class ConversionHistory {
    var id: UUID = UUID()
    var categoryKey: String = ""
    var fromUnitSymbol: String = ""
    var toUnitSymbol: String = ""
    var fromValue: Double = 0
    var toValue: Double = 0
    var exchangeRate: Double?
    var formulaExpression: String?
    var sourceRaw: String = ConversionSource.manual.rawValue
    var timestamp: Date = Date()

    var source: ConversionSource {
        get { ConversionSource(rawValue: sourceRaw) ?? .manual }
        set { sourceRaw = newValue.rawValue }
    }

    init(categoryKey: String, from: String, to: String, fromValue: Double, toValue: Double, exchangeRate: Double? = nil, formula: String? = nil, source: ConversionSource = .manual) {
        self.categoryKey = categoryKey
        self.fromUnitSymbol = from
        self.toUnitSymbol = to
        self.fromValue = fromValue
        self.toValue = toValue
        self.exchangeRate = exchangeRate
        self.formulaExpression = formula
        self.sourceRaw = source.rawValue
        self.timestamp = Date()
    }
}
