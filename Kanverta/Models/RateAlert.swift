import SwiftData
import Foundation

enum AlertDirection: String, Codable {
    case above
    case below
}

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
