import Foundation
import SwiftData
import UserNotifications
import OSLog

@MainActor
final class RateAlertService {
    private let logger = Logger.currency

    // MARK: - Notification Permission

    func requestNotificationPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            logger.info("Notification permission: \(granted ? "granted" : "denied")")
            return granted
        } catch {
            logger.error("Notification permission error: \(error.localizedDescription)")
            return false
        }
    }

    // MARK: - Check Alerts

    func checkAlerts(rates: [String: Double], alerts: [RateAlert], context: ModelContext) -> [RateAlert] {
        var triggeredAlerts: [RateAlert] = []

        for alert in alerts where alert.isActive && !alert.wasTriggered {
            guard let currentRate = rates[alert.toCurrency] else {
                continue
            }

            let shouldTrigger: Bool
            let epsilon = 1e-8
            switch alert.direction {
            case .above:
                shouldTrigger = currentRate >= alert.targetRate - epsilon
            case .below:
                shouldTrigger = currentRate <= alert.targetRate + epsilon
            }

            if shouldTrigger {
                alert.wasTriggered = true
                alert.triggeredAt = Date()
                triggeredAlerts.append(alert)
                logger.info("Alert triggered: \(alert.fromCurrency)/\(alert.toCurrency) \(alert.direction.rawValue) \(alert.targetRate)")
            }
        }

        if !triggeredAlerts.isEmpty {
            do {
                try context.save()
            } catch {
                logger.error("Failed to save triggered alerts: \(error.localizedDescription)")
            }
        }

        return triggeredAlerts
    }

    // MARK: - Schedule Notification

    func scheduleNotification(for alert: RateAlert, currentRate: Double) {
        let center = UNUserNotificationCenter.current()

        let content = UNMutableNotificationContent()
        content.title = String(localized: "notification.rateAlert.title")
        let directionSymbol = alert.direction == .above ? "≥" : "≤"
        let decimals = AppConstants.Currency.zeroDecimalCurrencies.contains(alert.toCurrency) ? 0 : 4
        let rateStr = String(format: "%.\(decimals)f", currentRate)
        let targetStr = String(format: "%.\(decimals)f", alert.targetRate)
        content.body = String(localized: "notification.rateAlert.body \(alert.fromCurrency) \(alert.toCurrency) \(rateStr) \(directionSymbol) \(targetStr)")
        content.sound = .default
        content.categoryIdentifier = "RATE_ALERT"

        let request = UNNotificationRequest(
            identifier: "rate-alert-\(alert.id.uuidString)",
            content: content,
            trigger: nil // Deliver immediately
        )

        center.add(request) { [weak self] error in
            if let error {
                self?.logger.error("Failed to schedule notification: \(error.localizedDescription)")
            } else {
                self?.logger.info("Notification scheduled for \(alert.fromCurrency)/\(alert.toCurrency)")
            }
        }
    }

    // MARK: - Process & Notify

    func processAlerts(rates: [String: Double], alerts: [RateAlert], context: ModelContext) {
        let triggered = checkAlerts(rates: rates, alerts: alerts, context: context)
        for alert in triggered {
            let currentRate = rates[alert.toCurrency] ?? 0
            scheduleNotification(for: alert, currentRate: currentRate)
        }
    }
}
