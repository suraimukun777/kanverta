import SwiftData
import Foundation

@Model
final class FavoriteConversion {
    var id: UUID = UUID()
    var categoryKey: String = ""
    var fromUnitSymbol: String = ""
    var toUnitSymbol: String = ""
    var isCustomUnit: Bool = false
    var displayOrder: Int = 0
    var usageCount: Int = 0
    var lastUsedAt: Date?
    var presetTag: String?
    var createdAt: Date = Date()
    var cachedFromValue: Double?
    var cachedToValue: Double?
    var cachedRate: Double?
    var cacheUpdatedAt: Date?

    init(categoryKey: String, fromUnitSymbol: String, toUnitSymbol: String, displayOrder: Int = 0, presetTag: String? = nil) {
        self.categoryKey = categoryKey
        self.fromUnitSymbol = fromUnitSymbol
        self.toUnitSymbol = toUnitSymbol
        self.displayOrder = displayOrder
        self.presetTag = presetTag
        self.createdAt = Date()
    }

    func recordUsage() {
        usageCount += 1
        lastUsedAt = Date()
    }
}
