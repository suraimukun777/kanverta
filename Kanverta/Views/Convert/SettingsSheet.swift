import SwiftUI
import SwiftData

struct SettingsSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query private var preferencesArray: [UserPreferences]
    @Query private var allHistory: [ConversionHistory]
    @Query private var allCachedRates: [CachedExchangeRate]

    @State private var showClearHistoryConfirm = false
    @State private var showClearCacheConfirm = false
    @State private var showPurchaseError = false
    @State private var purchaseErrorMessage = ""

    private var storeManager: StoreManager { StoreManager.shared }

    private var preferences: UserPreferences {
        if let existing = preferencesArray.first {
            return existing
        }
        let new = UserPreferences()
        modelContext.insert(new)
        return new
    }

    private let decimalOptions = [0, 2, 4, 6]

    private let currencies: [CurrencyInfo] = CurrencyService.allCurrencies

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Form {
                removeAdsSection
                displaySection
                currencySection
                notificationsSection
                privacySection
                dataSection
                helpSection
                aboutSection
            }
            .alert(String(localized: "settings.purchaseError"), isPresented: $showPurchaseError) {
                Button(String(localized: "button.done")) {}
            } message: {
                Text(purchaseErrorMessage)
            }
            .navigationTitle(String(localized: "settings.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "button.done")) { dismiss() }
                        .fontWeight(.medium)
                }
            }
        }
    }

    // MARK: - Remove Ads Section

    private var removeAdsSection: some View {
        Section {
            if storeManager.isAdFreeUnlocked {
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(String(localized: "settings.adFree"))
                            .font(.body.weight(.medium))
                        Text(String(localized: "settings.adFreeDescription"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(Color.kanvertaSuccess)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text(String(localized: "settings.removeAds"))
                        .font(.body.weight(.medium))
                    Text(String(localized: "settings.removeAdsDescription"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let errorMsg = storeManager.errorMessage {
                    Label(errorMsg, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                Button {
                    Task {
                        do {
                            try await storeManager.purchase()
                        } catch {
                            purchaseErrorMessage = error.localizedDescription
                            showPurchaseError = true
                        }
                    }
                } label: {
                    HStack {
                        Spacer()
                        if storeManager.isPurchasing {
                            ProgressView()
                        } else {
                            Text(storeManager.removeAdsProduct?.displayPrice ?? String(localized: "store.loading"))
                                .font(.headline)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.kanvertaAccent)
                .disabled(storeManager.isPurchasing || storeManager.removeAdsProduct == nil)

                Button {
                    Task { await storeManager.restore() }
                } label: {
                    Text(String(localized: "settings.restorePurchase"))
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                }

                Text(String(localized: "store.restoreHint"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Label(String(localized: "settings.premium"), systemImage: "star.circle")
        }
    }

    // MARK: - Display Section

    private var displaySection: some View {
        Section {
            Picker(String(localized: "settings.appearance"), selection: Binding(
                get: { preferences.appearanceMode },
                set: { preferences.appearanceMode = $0 }
            )) {
                ForEach(AppearanceMode.allCases, id: \.self) { mode in
                    Text(mode.localizedName).tag(mode)
                }
            }

            Picker(String(localized: "settings.decimalPlaces"), selection: Binding(
                get: { preferences.decimalPlaces },
                set: { preferences.decimalPlaces = $0 }
            )) {
                ForEach(decimalOptions, id: \.self) { count in
                    Text("\(count)").tag(count)
                }
            }

            Picker(String(localized: "settings.numberFormat"), selection: Binding(
                get: { preferences.numberFormatLocale },
                set: { preferences.numberFormatLocale = $0 }
            )) {
                Text("1,234.56 (US)").tag("en_US")
                Text("1.234,56 (EU)").tag("de_DE")
                Text("1 234,56 (FR)").tag("fr_FR")
                Text("1,234.56 (JP)").tag("ja_JP")
            }
        } header: {
            Label(String(localized: "settings.display"), systemImage: "textformat.size")
        }
    }

    // MARK: - Currency Section

    private var currencySection: some View {
        Section {
            Picker(String(localized: "settings.baseCurrency"), selection: Binding(
                get: { preferences.baseCurrency },
                set: { preferences.baseCurrency = $0 }
            )) {
                ForEach(currencies) { currency in
                    HStack {
                        Text(currency.flagEmoji)
                        Text("\(currency.code) — \(currency.name)")
                    }
                    .tag(currency.code)
                }
            }
            .pickerStyle(.navigationLink)

            Picker(String(localized: "settings.secondaryCurrency"), selection: Binding(
                get: { preferences.secondaryCurrency },
                set: { preferences.secondaryCurrency = $0 }
            )) {
                ForEach(currencies) { currency in
                    HStack {
                        Text(currency.flagEmoji)
                        Text("\(currency.code) — \(currency.name)")
                    }
                    .tag(currency.code)
                }
            }
            .pickerStyle(.navigationLink)
        } header: {
            Label(String(localized: "settings.currency"), systemImage: "dollarsign.circle")
        }
    }

    // MARK: - Notifications Section

    private var notificationsSection: some View {
        Section {
            Text(String(localized: "settings.rateAlertsHint"))
                .font(.caption)
                .foregroundStyle(.secondary)
        } header: {
            Label(String(localized: "settings.notifications"), systemImage: "bell")
        }
    }

    // MARK: - Privacy Section

    private var privacySection: some View {
        Section {
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Label(String(localized: "settings.privacySettings"), systemImage: "hand.raised")
            }
            .tint(.primary)
        } header: {
            Label(String(localized: "settings.privacy"), systemImage: "lock.shield")
        }
    }

    // MARK: - Data Section

    private var dataSection: some View {
        Section {
            Button {
                showClearCacheConfirm = true
            } label: {
                HStack {
                    Label(String(localized: "settings.clearCache"), systemImage: "arrow.triangle.2.circlepath")
                    Spacer()
                    Text("\(allCachedRates.count) \(String(localized: "%lld items"))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .tint(.primary)
            .confirmationDialog(
                String(localized: "settings.clearCache"),
                isPresented: $showClearCacheConfirm,
                titleVisibility: .visible
            ) {
                Button(String(localized: "settings.clearCache"), role: .destructive) { clearCache() }
                Button(String(localized: "button.cancel"), role: .cancel) {}
            } message: {
                Text(String(localized: "settings.clearCacheConfirm"))
            }

            Button {
                showClearHistoryConfirm = true
            } label: {
                HStack {
                    Label(String(localized: "settings.clearHistory"), systemImage: "clock.arrow.circlepath")
                    Spacer()
                    Text("\(allHistory.count) \(String(localized: "%lld items"))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .tint(.primary)
            .confirmationDialog(
                String(localized: "settings.clearHistory"),
                isPresented: $showClearHistoryConfirm,
                titleVisibility: .visible
            ) {
                Button(String(localized: "settings.deleteAllHistory"), role: .destructive) { clearHistory() }
                Button(String(localized: "button.cancel"), role: .cancel) {}
            } message: {
                Text(String(localized: "history.deleteConfirm"))
            }
        } header: {
            Label(String(localized: "settings.data"), systemImage: "externaldrive")
        }
    }

    // MARK: - Help Section

    private var helpSection: some View {
        Section {
            NavigationLink {
                HelpView()
            } label: {
                Label(String(localized: "help.title"), systemImage: "questionmark.circle")
            }
        }
    }

    // MARK: - About Section

    private var aboutSection: some View {
        Section {
            HStack {
                Text(String(localized: "settings.version"))
                Spacer()
                Text(appVersion)
                    .foregroundStyle(.secondary)
            }

            if let url = URL(string: AppConstants.URLs.frankfurterWebsite) {
                Link(destination: url) {
                    HStack {
                        Text(String(localized: "settings.poweredBy"))
                        Spacer()
                        Image(systemName: "arrow.up.right.square")
                            .foregroundStyle(.secondary)
                    }
                }
                .tint(.primary)
            }
        } header: {
            Label(String(localized: "settings.about"), systemImage: "info.circle")
        } footer: {
            Text(String(localized: "settings.footer \(AppConstants.appName)"))
                .frame(maxWidth: .infinity)
                .padding(.top, 12)
        }
    }

    // MARK: - Actions

    private func clearCache() {
        for item in allCachedRates {
            modelContext.delete(item)
        }
    }

    private func clearHistory() {
        for item in allHistory {
            modelContext.delete(item)
        }
    }
}

#Preview {
    SettingsSheet()
        .modelContainer(for: [
            UserPreferences.self,
            ConversionHistory.self,
            CachedExchangeRate.self,
        ])
}
