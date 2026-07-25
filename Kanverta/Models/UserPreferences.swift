import SwiftData
import SwiftUI

enum AppearanceMode: String, CaseIterable, Codable {
    case system
    case light
    case dark

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var localizedName: String {
        switch self {
        case .system: String(localized: "settings.appearance.system")
        case .light: String(localized: "settings.appearance.light")
        case .dark: String(localized: "settings.appearance.dark")
        }
    }
}

@Model
final class UserPreferences {
    var id: UUID = UUID()
    var themeMode: String = "system"
    var accentColorHex: String = AppConstants.Theme.defaultAccentColorHex
    var hapticEnabled: Bool = true
    /// - Warning: Dead field. Nothing reads this since the settings currency
    ///   pickers were removed; the conversion screen uses
    ///   `ConversionStateStore` instead. `init` below still assigns it, but no
    ///   consumer exists. Kept because `SchemaV1` is already shipped and
    ///   removing it would require a SchemaV2 migration stage. Delete when
    ///   SchemaV2 is introduced.
    var baseCurrency: String = "USD"
    /// - Warning: Dead field. See `baseCurrency`.
    var secondaryCurrency: String = "JPY"
    var numberFormatLocale: String = "en_US"
    var decimalPlaces: Int = 2
    var smartSortEnabled: Bool = true

    init() {
        self.id = UUID()
        if let regionCode = Locale.current.region?.identifier {
            self.numberFormatLocale = Locale.current.identifier
            self.baseCurrency = currencyForRegion(regionCode)
        }
    }

    var appearanceMode: AppearanceMode {
        get { AppearanceMode(rawValue: themeMode) ?? .system }
        set { themeMode = newValue.rawValue }
    }

    private func currencyForRegion(_ region: String) -> String {
        Locale.currencyCode(forRegionCode: region)
    }
}
