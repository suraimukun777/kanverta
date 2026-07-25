@testable import Kanverta

/// In-memory store so tests never touch real UserDefaults.
final class InMemoryConversionStateStore: ConversionStateStoring {
    var lastCurrencyPair: CurrencyPair?
    var lastSuggestedCountryCode: String?

    init(
        lastCurrencyPair: CurrencyPair? = nil,
        lastSuggestedCountryCode: String? = nil
    ) {
        self.lastCurrencyPair = lastCurrencyPair
        self.lastSuggestedCountryCode = lastSuggestedCountryCode
    }
}

/// Records every pair ever written so tests can assert no bad
/// intermediate state was persisted.
final class RecordingConversionStateStore: ConversionStateStoring {
    private(set) var writtenPairs: [CurrencyPair] = []

    var lastCurrencyPair: CurrencyPair? {
        didSet {
            if let pair = lastCurrencyPair { writtenPairs.append(pair) }
        }
    }
    var lastSuggestedCountryCode: String?

    init(
        lastCurrencyPair: CurrencyPair? = nil,
        lastSuggestedCountryCode: String? = nil
    ) {
        self.lastCurrencyPair = lastCurrencyPair
        self.lastSuggestedCountryCode = lastSuggestedCountryCode
    }
}
