import SwiftUI
import SwiftData
import OSLog
import WidgetKit

/// Convert → Travel 間で通貨ペア・金額を共有するための軽量モデル
@Observable
final class SharedConversionState {
    var fromCurrency: String = "USD"
    var toCurrency: String = "JPY"
    var amount: String = ""
    var convertedAmount: Double?
}

struct ContentView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    /// 既定のお気に入りを入れたかどうか。お気に入りが空かどうかで代用すると、
    /// 全部消したユーザーが起動のたびに既定を蘇らせられる。
    @AppStorage("hasSeededDefaultFavorites") private var hasSeededDefaultFavorites = false
    @State private var selectedTab: AppTab = .convert
    @State private var showSplash = true
    @State private var sharedConversion = SharedConversionState()
    @Environment(\.modelContext) private var modelContext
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
            TabView(selection: $selectedTab) {
                ConvertScreen(sharedConversion: sharedConversion)
                    .tabItem {
                        Label(String(localized: "tab.convert"), systemImage: "coloncurrencysign.arrow.trianglehead.counterclockwise.rotate.90")
                    }
                    .tag(AppTab.convert)
                    .accessibilityIdentifier("tab.convert")

                TravelScreen(sharedConversion: sharedConversion)
                    .tabItem {
                        Label(String(localized: "tab.travel"), systemImage: "airplane.departure")
                    }
                    .tag(AppTab.travel)
                    .accessibilityIdentifier("tab.travel")
            }
            .tint(Color.kanvertaAccent)

            if !AdManager.shared.isAdFree {
                BannerAdView()
                    .frame(height: AppConstants.Layout.bannerAdHeight)
                    .background(Color(.systemBackground).ignoresSafeArea(edges: .bottom))
            }
        }
        .onAppear {
            seedDefaultDataIfNeeded()
            configureTabBarAppearance()
        }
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

    private func configureTabBarAppearance() {
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }
}

enum AppTab: String, Hashable {
    case convert, travel
}
