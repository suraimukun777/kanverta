import Foundation

// MARK: - Model

/// A from/to conversion pair, persisted as a single unit.
///
/// Storing both codes under one key makes a partially-written pair
/// impossible: there is no window in which `from` is updated but `to`
/// is not.
struct CurrencyPair: Equatable {
    let from: String
    let to: String
}

// MARK: - Protocol

/// Persists the user's last-used conversion state across app launches.
///
/// `AnyObject` is required: `ConvertViewModel` holds the store in a `let`
/// and mutates it, which only works for a reference type.
protocol ConversionStateStoring: AnyObject {
    var lastCurrencyPair: CurrencyPair? { get set }
    var lastSuggestedCountryCode: String? { get set }
}

// MARK: - UserDefaults Implementation

/// App Group backed store used in production.
///
/// The App Group suite is shared with the widget extension, so conversion
/// state survives app termination and is reachable from widgets later.
final class UserDefaultsConversionStateStore: ConversionStateStoring {

    private let defaults: UserDefaults

    /// - Parameter defaults: Injection point for tests. Defaults to the
    ///   App Group suite, falling back to `.standard` if unavailable.
    init(defaults: UserDefaults? = nil) {
        self.defaults = defaults
            ?? UserDefaults(suiteName: SharedConstants.appGroupID)
            ?? .standard
    }

    var lastCurrencyPair: CurrencyPair? {
        get {
            guard let raw = defaults.stringArray(forKey: SharedConstants.StateKey.lastCurrencyPair),
                  raw.count == 2,
                  !raw[0].isEmpty,
                  !raw[1].isEmpty,
                  raw[0] != raw[1] else { return nil }
            return CurrencyPair(from: raw[0], to: raw[1])
        }
        set {
            guard let newValue else {
                defaults.removeObject(forKey: SharedConstants.StateKey.lastCurrencyPair)
                return
            }
            // C3 (M7): symmetric with the getter, which rejects `from ==
            // to` on read. Without this, a same-currency pair would
            // silently overwrite (and lose) whatever valid pair was
            // previously stored, only for the getter to then reject it and
            // return nil on the next read — a worse outcome than simply
            // ignoring the write. `ConvertViewModel.persistCurrencyPair()`
            // already guards against calling this with `from == to`, so in
            // practice this only protects future callers.
            guard newValue.from != newValue.to else { return }
            defaults.set([newValue.from, newValue.to], forKey: SharedConstants.StateKey.lastCurrencyPair)
        }
    }

    var lastSuggestedCountryCode: String? {
        get { defaults.string(forKey: SharedConstants.StateKey.lastSuggestedCountryCode) }
        set { defaults.set(newValue, forKey: SharedConstants.StateKey.lastSuggestedCountryCode) }
    }
}
