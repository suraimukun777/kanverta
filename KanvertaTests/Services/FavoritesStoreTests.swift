import XCTest
import SwiftData
@testable import Kanverta

@MainActor
final class FavoritesStoreTests: XCTestCase {
    private var container: ModelContainer!
    private var store: FavoritesStore!

    override func setUp() async throws {
        try await super.setUp()
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: FavoriteConversion.self, configurations: config)
        store = FavoritesStore(modelContext: container.mainContext)
    }

    private func fetchAll() throws -> [FavoriteConversion] {
        try container.mainContext.fetch(FetchDescriptor<FavoriteConversion>())
    }

    func testAddSetsFieldsAndCategory() throws {
        store.add(from: "USD", to: "JPY")

        let all = try fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all.first?.categoryKey, "currency")
        XCTAssertEqual(all.first?.fromUnitSymbol, "USD")
        XCTAssertEqual(all.first?.toUnitSymbol, "JPY")
    }

    func testAddAssignsNextDisplayOrder() throws {
        store.add(from: "USD", to: "JPY")
        store.add(from: "EUR", to: "JPY")

        let orders = try fetchAll().map(\.displayOrder).sorted()
        XCTAssertEqual(orders, [0, 1])
    }

    func testIsFavoriteDistinguishesDirection() {
        store.add(from: "USD", to: "JPY")

        XCTAssertTrue(store.isFavorite(from: "USD", to: "JPY"))
        XCTAssertFalse(store.isFavorite(from: "JPY", to: "USD"), "方向は区別する")
    }

    func testRemoveAllDeletesDuplicatesButKeepsOtherPairs() throws {
        store.add(from: "USD", to: "JPY")
        store.add(from: "USD", to: "JPY")   // 「+」シートからの重複登録を再現
        store.add(from: "EUR", to: "JPY")

        store.removeAll(from: "USD", to: "JPY")

        let remaining = try fetchAll()
        XCTAssertEqual(remaining.count, 1)
        XCTAssertEqual(remaining.first?.fromUnitSymbol, "EUR")
    }

    func testToggleAddsThenRemoves() {
        XCTAssertTrue(store.toggle(from: "USD", to: "JPY"), "未登録→登録は true を返す")
        XCTAssertTrue(store.isFavorite(from: "USD", to: "JPY"))

        XCTAssertFalse(store.toggle(from: "USD", to: "JPY"), "登録済み→解除は false を返す")
        XCTAssertFalse(store.isFavorite(from: "USD", to: "JPY"))
    }

    func testClearAllRemovesEverything() throws {
        store.add(from: "USD", to: "JPY")
        store.add(from: "EUR", to: "GBP")

        store.clearAll()

        XCTAssertEqual(try fetchAll().count, 0)
    }

    // MARK: - 既定お気に入りのシード

    func testSeedInsertsDefaultsOnFirstRun() throws {
        let didSeed = store.seedDefaultsIfNeeded(alreadySeeded: false)

        XCTAssertTrue(didSeed)
        let pairs = try fetchAll()
            .sorted { $0.displayOrder < $1.displayOrder }
            .map { "\($0.fromUnitSymbol)/\($0.toUnitSymbol)" }
        XCTAssertEqual(pairs, ["USD/JPY", "EUR/USD", "GBP/USD", "USD/CNY"])
    }

    /// 本題のバグ: 全削除したユーザーは「お気に入りが空」という一点で
    /// 新規インストールと見分けがつかず、再起動のたびに既定が蘇っていた。
    /// 空かどうかではなくシード済みフラグで判定すること。
    func testSeedDoesNotRestoreDefaultsAfterUserDeletedThemAll() throws {
        store.seedDefaultsIfNeeded(alreadySeeded: false)
        store.clearAll()

        let didSeed = store.seedDefaultsIfNeeded(alreadySeeded: true)

        XCTAssertFalse(didSeed)
        XCTAssertEqual(try fetchAll().count, 0, "ユーザーが消した既定は復活しない")
    }

    /// フラグ導入前から使っているユーザーは alreadySeeded=false で初回を迎える。
    /// 既にお気に入りを持っているなら、その上に既定を積んではいけない。
    func testSeedSkipsWhenUserAlreadyHasFavorites() throws {
        store.add(from: "CHF", to: "JPY")

        let didSeed = store.seedDefaultsIfNeeded(alreadySeeded: false)

        XCTAssertFalse(didSeed)
        XCTAssertEqual(try fetchAll().count, 1)
    }

    // MARK: - レートの取得（ウィジェット・一覧・複数通貨の行で使う）

    /// cachedRate はどこからも書かれておらず、お気に入りウィジェットが
    /// ずっと「--」だった。
    func testRefreshRatesFillsCachedRateForEachFavorite() async throws {
        store.add(from: "USD", to: "JPY")
        store.add(from: "EUR", to: "USD")
        let service = MockCurrencyService(ratesByBase: ["USD": ["JPY": 150], "EUR": ["USD": 1.1]])

        await store.refreshRates(using: service)

        let rates = Dictionary(uniqueKeysWithValues: try fetchAll().map { ("\($0.fromUnitSymbol)>\($0.toUnitSymbol)", $0.cachedRate) })
        XCTAssertEqual(rates["USD>JPY"] ?? nil, 150)
        XCTAssertEqual(rates["EUR>USD"] ?? nil, 1.1)
    }

    /// 取れなかった通貨は、前に取れたレートを残す（「--」に戻さない）。
    func testRefreshRatesKeepsPreviousRateWhenFetchFails() async throws {
        store.add(from: "EUR", to: "USD")
        try fetchAll().first?.cachedRate = 1.05
        let service = MockCurrencyService(throwingBases: ["EUR"])

        await store.refreshRates(using: service)

        XCTAssertEqual(try fetchAll().first?.cachedRate, 1.05)
    }

    /// お気に入りが無ければ、レートを取りに行かない。
    func testRefreshRatesWithNoFavoritesMakesNoRequests() async {
        let service = MockCurrencyService(rates: ["JPY": 150])

        await store.refreshRates(using: service)

        XCTAssertEqual(service.convertCallCount, 0)
        XCTAssertEqual(service.fetchLatestRatesCallCount, 0)
    }
}
