import SwiftUI
import SwiftData

/// The two tabs (conversion, exchange check) and the ad banner below them.
///
/// Owns the conversion view model so both tabs share one currency pair:
/// changing a currency on either tab changes it on the other.
struct MainTabView: View {
    enum Tab: Hashable {
        case convert
        case exchangeCheck
    }

    @Environment(\.modelContext) private var modelContext
    @State private var selectedTab: Tab = .convert
    @State private var convertViewModel: ConvertViewModel?
    @State private var exchangeCheckViewModel: ExchangeCheckViewModel?
    @State private var locationService: LocationService?
    /// Pair from a tapped widget, held until the view model exists (a tap
    /// that launches the app arrives before it is made).
    @State private var widgetPair: (from: String, to: String)?

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if let convertViewModel, let exchangeCheckViewModel {
                    TabView(selection: $selectedTab) {
                        ConvertScreen(viewModel: convertViewModel, locationService: locationService)
                            .tabItem {
                                Label(String(localized: "tab.convert"),
                                      systemImage: "coloncurrencysign.arrow.trianglehead.counterclockwise.rotate.90")
                            }
                            .tag(Tab.convert)
                            .accessibilityIdentifier("tab.convert")

                        ExchangeCheckScreen(viewModel: exchangeCheckViewModel)
                            .tabItem {
                                Label(String(localized: "tab.exchangeCheck"), systemImage: "banknote")
                            }
                            .tag(Tab.exchangeCheck)
                            .accessibilityIdentifier("tab.exchangeCheck")
                    }
                    .tint(Color.kanvertaAccent)
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }

            AdBannerSlot()
        }
        // Without this the keyboard shrinks the whole stack and lifts the tab
        // bar and the ad banner above it, where they cover the exchange
        // check's fields (seen on an iPhone SE). The exchange check scrolls
        // the focused field into view itself.
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .task {
            guard convertViewModel == nil else { return }
            let vm = ConvertViewModel(modelContainer: modelContext.container)
            vm.modelContext = modelContext
            convertViewModel = vm

            let service = DIContainer.shared.resolveOptional(CurrencyServiceProtocol.self)
                ?? CurrencyService(modelContainer: modelContext.container)
            exchangeCheckViewModel = ExchangeCheckViewModel(pair: vm, service: service)

            let locService = DIContainer.shared.resolveOptional(LocationServiceProtocol.self) as? LocationService
                ?? LocationService()
            locationService = locService
            locService.requestLocationDetection()

            await vm.fetchInitialRate()
            applyWidgetPair()
        }
        .onOpenURL { url in
            guard let pair = WidgetDeepLink.pair(from: url) else { return }
            widgetPair = pair
            selectedTab = .convert
            applyWidgetPair()
        }
    }

    private func applyWidgetPair() {
        guard let convertViewModel, let pair = widgetPair else { return }
        widgetPair = nil
        if pair.from != convertViewModel.fromCurrency || pair.to != convertViewModel.toCurrency {
            convertViewModel.batchUpdate(from: pair.from, to: pair.to)
        }
    }
}

/// The ad banner below the tab bar, unless ads were removed.
struct AdBannerSlot: View {
    var body: some View {
        if !AdManager.shared.isAdFree {
            // Height comes from BannerAdView.sizeThatFits (Google's adaptive
            // size: about 50pt on iPhone, taller on iPad). A fixed 50pt frame
            // let the taller iPad ad spill over the keypad's bottom row.
            BannerAdView()
                .background(Color(.systemBackground).ignoresSafeArea(edges: .bottom))
        }
    }
}
