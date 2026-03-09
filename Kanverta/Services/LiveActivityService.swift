import ActivityKit
import Foundation
import OSLog

@MainActor
final class LiveActivityService {
    private var currentActivity: Activity<RateTrackingAttributes>?
    private let logger = Logger.data

    var isTracking: Bool {
        currentActivity != nil
    }

    func restoreExistingActivity() {
        if let existing = Activity<RateTrackingAttributes>.activities.first {
            currentActivity = existing
            logger.info("Restored existing Live Activity")
        }
    }

    func startTracking(from: String, to: String, rate: Double, previousRate: Double?) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            logger.warning("Live Activities not enabled")
            return
        }

        // End existing activity first
        await stopTracking()

        let attributes = RateTrackingAttributes(fromCurrency: from, toCurrency: to)
        let state = RateTrackingAttributes.ContentState(
            currentRate: rate,
            previousRate: previousRate ?? rate,
            lastUpdated: Date()
        )

        do {
            let activity = try Activity.request(
                attributes: attributes,
                content: .init(state: state, staleDate: nil),
                pushType: nil
            )
            currentActivity = activity
            logger.info("Started Live Activity for \(from)/\(to)")
        } catch {
            logger.error("Failed to start Live Activity: \(error.localizedDescription)")
        }
    }

    func updateTracking(rate: Double, previousRate: Double?) async {
        guard let activity = currentActivity else { return }

        let state = RateTrackingAttributes.ContentState(
            currentRate: rate,
            previousRate: previousRate ?? rate,
            lastUpdated: Date()
        )

        let staleDate = Calendar.current.date(byAdding: .hour, value: 1, to: Date())
        await activity.update(.init(state: state, staleDate: staleDate))
        logger.info("Updated Live Activity: rate=\(rate)")
    }

    func stopTracking() async {
        guard let activity = currentActivity else { return }
        await activity.end(nil, dismissalPolicy: .immediate)
        currentActivity = nil
        logger.info("Stopped Live Activity")
    }
}
