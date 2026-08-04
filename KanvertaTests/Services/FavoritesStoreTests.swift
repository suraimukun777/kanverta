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
}
