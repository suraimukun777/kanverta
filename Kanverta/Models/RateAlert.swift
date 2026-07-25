import SwiftData
import Foundation

enum AlertDirection: String, Codable {
    case above
    case below
}

/// - Warning: Dead model. Rate alerts were removed (RateAlertSheet,
///   RateAlertService, and the notification/scheduling glue that populated
///   and read this model are all gone). Nothing reads or writes `RateAlert`
///   anymore. Kept — and kept in `SchemaV1` — because `SchemaV1` is already
///   shipped to the App Store and removing a model would require a
///   `SchemaV2` migration stage, which is out of proportion to deleting a
///   dead type. See `UserPreferences.baseCurrency` for the same pattern.
///   Delete when SchemaV2 is introduced.
@Model
final class RateAlert {
    var id: UUID = UUID()
    var fromCurrency: String = ""
    var toCurrency: String = ""
    var targetRate: Double = 0
    var directionRaw: String = AlertDirection.above.rawValue
    var isActive: Bool = true
    var wasTriggered: Bool = false
    var triggeredAt: Date?
    var createdAt: Date = Date()

    var direction: AlertDirection {
        get { AlertDirection(rawValue: directionRaw) ?? .above }
        set { directionRaw = newValue.rawValue }
    }

    init(from: String, to: String, targetRate: Double, direction: AlertDirection) {
        self.fromCurrency = from
        self.toCurrency = to
        self.targetRate = targetRate
        self.directionRaw = direction.rawValue
        self.createdAt = Date()
    }

    /// Reset the trigger state so the alert can fire again.
    func resetTrigger() {
        wasTriggered = false
        triggeredAt = nil
    }
}
