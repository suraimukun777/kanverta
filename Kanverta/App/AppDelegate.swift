import UIKit
import UserNotifications
import BackgroundTasks
import WidgetKit
import OSLog

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        registerBackgroundTasks()
        return true
    }

    // MARK: - Background Tasks

    private func registerBackgroundTasks() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: AppConstants.BackgroundTask.rateCheckIdentifier,
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else { return }
            self.handleRateCheckTask(refreshTask)
        }
    }

    func scheduleRateCheckTask() {
        let request = BGAppRefreshTaskRequest(identifier: AppConstants.BackgroundTask.rateCheckIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: AppConstants.Timing.backgroundRefreshIntervalSeconds)
        do {
            try BGTaskScheduler.shared.submit(request)
            Logger.network.info("Scheduled background rate check task")
        } catch {
            Logger.network.error("Failed to schedule rate check: \(error.localizedDescription)")
        }
    }

    private func handleRateCheckTask(_ task: BGAppRefreshTask) {
        scheduleRateCheckTask() // Reschedule

        let fetchTask = Task { @MainActor in
            do {
                let service = DIContainer.shared.resolveOptional(CurrencyServiceProtocol.self)
                if let service = service as? CurrencyService {
                    _ = try await service.fetchLatestRates(base: "USD")
                }
                // Check alerts if service is available
                if let alertService = DIContainer.shared.resolveOptional(RateAlertService.self) {
                    Logger.network.debug("Alert service available for background check: \(String(describing: alertService))")
                }
                WidgetCenter.shared.reloadAllTimelines()
                task.setTaskCompleted(success: true)
            } catch {
                Logger.network.error("Background rate check failed: \(error.localizedDescription)")
                task.setTaskCompleted(success: false)
            }
        }
        task.expirationHandler = { fetchTask.cancel() }
    }

    // MARK: - Notification Delegate

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .badge]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        Logger.data.info("Notification tapped: \(response.notification.request.identifier)")
    }
}
