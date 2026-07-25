import UIKit
import UserNotifications
import BackgroundTasks
import OSLog

final class AppDelegate: NSObject, UIApplicationDelegate {

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        cleanUpLegacyAlertAndLiveActivityScheduling()
        return true
    }

    // MARK: - Legacy Cleanup

    /// Upgrade shim for users coming from a version that had rate alerts and
    /// Live Activity. Those features scheduled real system-level work —
    /// `UNUserNotificationCenter` notification requests (`RateAlertService`)
    /// and a `BGAppRefreshTask` (`AppConstants.BackgroundTask.rateCheckIdentifier`,
    /// registered here) — that the system holds onto independently of the
    /// app's code. Deleting the Swift code that created them does not cancel
    /// them: a user who set an alert on the shipped version would still get
    /// "the rate reached ¥150" notifications firing for a feature that no
    /// longer exists in the app.
    ///
    /// Both calls are idempotent (cancelling nothing is a no-op) and there is
    /// no other notification or background-task feature in the app, so this
    /// runs unconditionally on every launch rather than gating it behind a
    /// version check. Safe to delete once the pre-removal version is no
    /// longer meaningfully in the wild.
    private func cleanUpLegacyAlertAndLiveActivityScheduling() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        BGTaskScheduler.shared.cancelAllTaskRequests()
    }
}
