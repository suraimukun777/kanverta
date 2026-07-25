import XCTest
@testable import Kanverta

final class ConversionStateStoreTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "test.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testEmptyStoreReturnsNil() {
        let store = UserDefaultsConversionStateStore(defaults: defaults)
        XCTAssertNil(store.lastCurrencyPair)
        XCTAssertNil(store.lastSuggestedCountryCode)
    }

    func testRoundTripsCurrencyPair() {
        let store = UserDefaultsConversionStateStore(defaults: defaults)
        store.lastCurrencyPair = CurrencyPair(from: "EUR", to: "GBP")

        let reopened = UserDefaultsConversionStateStore(defaults: defaults)
        XCTAssertEqual(reopened.lastCurrencyPair, CurrencyPair(from: "EUR", to: "GBP"))
    }

    func testRoundTripsSuggestedCountry() {
        let store = UserDefaultsConversionStateStore(defaults: defaults)
        store.lastSuggestedCountryCode = "FR"

        let reopened = UserDefaultsConversionStateStore(defaults: defaults)
        XCTAssertEqual(reopened.lastSuggestedCountryCode, "FR")
    }

    func testIdenticalPairIsRejectedOnRead() {
        // A same-currency pair is meaningless and must never be restored,
        // even if something manages to write one.
        defaults.set(["JPY", "JPY"], forKey: SharedConstants.StateKey.lastCurrencyPair)
        let store = UserDefaultsConversionStateStore(defaults: defaults)
        XCTAssertNil(store.lastCurrencyPair)
    }

    func testSameCurrencyPairIsIgnoredOnWrite() {
        // C3 (M7): the setter is now symmetric with the getter, which
        // already rejects `from == to` on read (see
        // testIdenticalPairIsRejectedOnRead). Writing a same-currency pair
        // must not clobber whatever valid pair was previously stored.
        let store = UserDefaultsConversionStateStore(defaults: defaults)
        store.lastCurrencyPair = CurrencyPair(from: "EUR", to: "GBP")
        store.lastCurrencyPair = CurrencyPair(from: "USD", to: "USD")

        let reopened = UserDefaultsConversionStateStore(defaults: defaults)
        XCTAssertEqual(reopened.lastCurrencyPair, CurrencyPair(from: "EUR", to: "GBP"))
    }

    func testMalformedStoredValueIsRejected() {
        defaults.set(["EUR"], forKey: SharedConstants.StateKey.lastCurrencyPair)
        let store = UserDefaultsConversionStateStore(defaults: defaults)
        XCTAssertNil(store.lastCurrencyPair)
    }

    func testInMemoryStoreRoundTrips() {
        let store = InMemoryConversionStateStore()
        store.lastCurrencyPair = CurrencyPair(from: "JPY", to: "USD")
        store.lastSuggestedCountryCode = "JP"

        XCTAssertEqual(store.lastCurrencyPair, CurrencyPair(from: "JPY", to: "USD"))
        XCTAssertEqual(store.lastSuggestedCountryCode, "JP")
    }

    func testSettingSuggestedCountryToNilClearsIt() {
        let store = UserDefaultsConversionStateStore(defaults: defaults)
        store.lastSuggestedCountryCode = "FR"
        store.lastSuggestedCountryCode = nil

        let reopened = UserDefaultsConversionStateStore(defaults: defaults)
        XCTAssertNil(reopened.lastSuggestedCountryCode)
    }

    func testSettingCurrencyPairToNilClearsIt() {
        let store = UserDefaultsConversionStateStore(defaults: defaults)
        store.lastCurrencyPair = CurrencyPair(from: "EUR", to: "GBP")
        store.lastCurrencyPair = nil

        let reopened = UserDefaultsConversionStateStore(defaults: defaults)
        XCTAssertNil(reopened.lastCurrencyPair)
    }

    func testRecordingStoreDoesNotRecordInitialValue() {
        // didSet does not fire for assignments made inside init, so the
        // constructor's initial value must not appear in writtenPairs.
        let store = RecordingConversionStateStore(lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY"))
        XCTAssertTrue(store.writtenPairs.isEmpty)
    }

    func testRecordingStoreRecordsSubsequentWrites() {
        let store = RecordingConversionStateStore()
        store.lastCurrencyPair = CurrencyPair(from: "USD", to: "JPY")
        store.lastCurrencyPair = CurrencyPair(from: "EUR", to: "GBP")

        XCTAssertEqual(store.writtenPairs, [
            CurrencyPair(from: "USD", to: "JPY"),
            CurrencyPair(from: "EUR", to: "GBP"),
        ])
    }
}
