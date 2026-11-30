import SwiftUI
import SwiftData
import OSLog
import WidgetKit

struct ContentView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    /// 既定のお気に入りを入れたかどうか。お気に入りが空かどうかで代用すると、
    /// 全部消したユーザーが起動のたびに既定を蘇らせられる。
    @AppStorage("hasSeededDefaultFavorites") private var hasSeededDefaultFavorites = false
    @State private var showSplash = true
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query private var preferences: [UserPreferences]

    private var userPrefs: UserPreferences {
        preferences.first ?? UserPreferences()
    }

    var body: some View {
        ZStack {
            Group {
                if hasCompletedOnboarding {
                    mainContent
                } else {
                    OnboardingView(hasCompletedOnboarding: $hasCompletedOnboarding)
                }
            }
            .opacity(showSplash ? 0 : 1)

            if showSplash {
                SplashScreenView {
                    withAnimation(.easeInOut(duration: 0.4)) {
                        showSplash = false
                    }
                }
                .transition(.opacity)
            }
        }
        .preferredColorScheme(userPrefs.appearanceMode.colorScheme)
    }

    @ViewBuilder
    private var mainContent: some View {
        VStack(spacing: 0) {
            ConvertScreen()

            if !AdManager.shared.isAdFree {
                // Height comes from BannerAdView.sizeThatFits (Google's adaptive
                // size: about 50pt on iPhone, taller on iPad). A fixed 50pt frame
                // let the taller iPad ad spill over the keypad's bottom row.
                BannerAdView()
                    .background(Color(.systemBackground).ignoresSafeArea(edges: .bottom))
            }
        }
        .onAppear {
            seedDefaultDataIfNeeded()
        }
        // Keep the favorites' rates (widget, favorites list, multi-currency
        // row) current: on launch and whenever the app comes back.
        .task { await refreshFavoriteRates() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await refreshFavoriteRates() }
            }
        }
    }

    private func refreshFavoriteRates() async {
        guard let service = DIContainer.shared.resolveOptional(CurrencyServiceProtocol.self) else { return }
        await FavoritesStore(modelContext: modelContext).refreshRates(using: service)
    }

    private func seedDefaultDataIfNeeded() {
        if preferences.isEmpty {
            let prefs = UserPreferences()
            modelContext.insert(prefs)
        }

        let store = FavoritesStore(modelContext: modelContext)
        store.seedDefaultsIfNeeded(alreadySeeded: hasSeededDefaultFavorites)
        // 挿入したかどうかに関わらず立てる。既にお気に入りを持っていた
        // ユーザー（フラグ導入前からの利用者）も、以降は判定を通さない。
        hasSeededDefaultFavorites = true

        do {
            try modelContext.save()
        } catch {
            Logger.data.error("Failed to save seed data: \(error.localizedDescription)")
        }
        store.syncToWidget()
    }
}
