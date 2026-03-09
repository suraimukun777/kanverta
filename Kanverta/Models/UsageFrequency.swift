import SwiftData
import Foundation

@Model
final class UsageFrequency {
    var id: UUID = UUID()
    var conversionKey: String = ""
    var categoryKey: String = ""
    var fromUnitSymbol: String = ""
    var toUnitSymbol: String = ""
    var totalUses: Int = 0
    var usesThisWeek: Int = 0
    var lastResetDate: Date = Date()
    var lastUsedAt: Date = Date()

    init(categoryKey: String, from: String, to: String) {
        self.conversionKey = "\(categoryKey):\(from):\(to)"
        self.categoryKey = categoryKey
        self.fromUnitSymbol = from
        self.toUnitSymbol = to
        self.lastResetDate = Date()
        self.lastUsedAt = Date()
    }

    func recordUse() {
        totalUses += 1
        usesThisWeek += 1
        lastUsedAt = Date()

        let calendar = Calendar.current
        if let weekAgo = calendar.date(byAdding: .day, value: -7, to: Date()),
           lastResetDate < weekAgo {
            usesThisWeek = 1
            lastResetDate = Date()
        }
    }

    var score: Double {
        // Weight: 30% lifetime usage, 70% recent usage
        Double(totalUses) * 0.3 + Double(usesThisWeek) * 0.7
    }
}
