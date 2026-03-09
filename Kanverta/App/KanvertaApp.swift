import SwiftUI
import SwiftData
import OSLog
import GoogleMobileAds
import AppTrackingTransparency

@main
struct KanvertaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    let modelContainer: ModelContainer

    init() {
        GADMobileAds.sharedInstance().start(completionHandler: nil)

        let schema = Schema([
            FavoriteConversion.self,
            ConversionHistory.self,
            CachedExchangeRate.self,
            RateAlert.self,
            UserPreferences.self,
            UsageFrequency.self,
        ])

        let config: ModelConfiguration
        if let appGroupURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: SharedConstants.appGroupID
        ) {
            config = ModelConfiguration(
                schema: schema,
                url: appGroupURL.appendingPathComponent("Kanverta.store"),
                allowsSave: true
            )
        } else {
            config = ModelConfiguration(schema: schema)
        }

        do {
            modelContainer = try ModelContainer(
                for: schema,
                migrationPlan: KanvertaMigrationPlan.self,
                configurations: config
            )
        } catch {
            Logger.data.error("Failed to create persistent container: \(error.localizedDescription). Using in-memory fallback.")
            do {
                let fallbackConfig = ModelConfiguration(isStoredInMemoryOnly: true)
                modelContainer = try ModelContainer(for: schema, configurations: [fallbackConfig])
            } catch {
                fatalError("Failed to create both persistent and in-memory ModelContainer: \(error.localizedDescription)")
            }
        }

        registerServices()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .tint(Color.kanvertaAccent)
        }
        .modelContainer(modelContainer)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active && hasCompletedOnboarding {
                requestTrackingAuthorization()
            }
        }
    }

    private func requestTrackingAuthorization() {
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            ATTrackingManager.requestTrackingAuthorization { _ in }
        }
    }

    // MARK: - DI Registration

    private func registerServices() {
        let container = DIContainer.shared

        // Singletons (existing shared instances)
        container.registerSingleton(StoreManager.self, instance: StoreManager.shared)
        container.registerSingleton(AdManager.self, instance: AdManager.shared)

        // Lazy singletons
        container.registerLazySingleton(NetworkMonitor.self) {
            NetworkMonitor()
        }

        // Lazy singletons (location)
        container.registerLazySingleton(LocationServiceProtocol.self) {
            LocationService()
        }

        // Factories (new instance each time)
        let mc = modelContainer
        container.register(CurrencyServiceProtocol.self) {
            CurrencyService(modelContainer: mc)
        }
    }
}
