import SwiftData
import Foundation

@Model
final class CachedExchangeRate {
    var id: UUID = UUID()
    var baseCurrency: String = ""
    var targetCurrency: String = ""
    var rate: Double = 0
    var fetchedAt: Date = Date()
    var nextUpdateAt: Date?
    var isHistorical: Bool = false
    var historicalDate: Date?

    init(base: String, target: String, rate: Double, fetchedAt: Date = Date(), nextUpdateAt: Date? = nil, isHistorical: Bool = false, historicalDate: Date? = nil) {
        self.baseCurrency = base
        self.targetCurrency = target
        self.rate = rate
        self.fetchedAt = fetchedAt
        self.nextUpdateAt = nextUpdateAt
        self.isHistorical = isHistorical
        self.historicalDate = historicalDate
    }
}
