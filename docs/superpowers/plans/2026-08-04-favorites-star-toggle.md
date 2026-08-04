# お気に入り★の再設計 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** ツールバーの★を「今のペアの登録トグル」にし、お気に入り一覧を履歴シートのタブ（+★長押し）へ移す。

**Architecture:** 登録・解除・ウィジェット同期を新設の `FavoritesStore`（`ModelContext` を持つ `@MainActor` struct）に集約し、ConvertScreen の★トグルと一覧ビューの両方から使う。現 `FavoritesSheet` は一覧部分を `FavoritesListView` に抽出して `HistorySheet` のセグメントタブに埋め込み、単独シートは廃止する。

**Tech Stack:** SwiftUI / SwiftData / WidgetKit / XCTest。仕様書: `docs/superpowers/specs/2026-08-04-favorites-star-redesign-design.md`

## Global Constraints

- 新規 UI 文字列は 8言語すべて（en, ja, zh-Hans, ko, es, fr, de, pt-BR）の `Localizable.strings` に追加する
- 新規ファイル追加後は `xcodegen generate` を実行してからビルドする（project.yml はディレクトリ glob）
- SwiftData の fetch 失敗は `Logger.data` でログし、無言の失敗にしない
- テストコマンド: `cd /Users/kugeraihikaru/アプリ/app2/Kanverta && xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:KanvertaTests 2>&1 | grep -E "error:|Executed|TEST" | tail -5`
- 作業ブランチ: `feature/favorites-star-toggle`（main から分岐。Task 1 Step 0 で作成）

---

### Task 1: FavoritesStore

**Files:**
- Create: `Kanverta/Services/FavoritesStore.swift`
- Test: `KanvertaTests/Services/FavoritesStoreTests.swift`

**Interfaces:**
- Consumes: `FavoriteConversion`（既存モデル。`init(categoryKey:fromUnitSymbol:toUnitSymbol:displayOrder:presetTag:)`）、`WidgetDataService.saveFavorites(_:)`、`SharedFavorite(id:fromCurrency:toCurrency:rate:)`
- Produces: `FavoritesStore(modelContext:)` と `isFavorite(from:to:) -> Bool` / `add(from:to:)` / `removeAll(from:to:)` / `@discardableResult toggle(from:to:) -> Bool`（返り値=トグル後に登録済みか） / `clearAll()` / `syncToWidget()`。Task 2 と Task 3 がこの型を使う。

- [ ] **Step 0: ブランチ作成**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && git switch -c feature/favorites-star-toggle
```

- [ ] **Step 1: 失敗するテストを書く**

`KanvertaTests/Services/FavoritesStoreTests.swift` を新規作成:

```swift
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
```

- [ ] **Step 2: テストが失敗（コンパイルエラー）することを確認**

```bash
xcodegen generate
```

その後 Global Constraints のテストコマンドに `-only-testing:KanvertaTests/FavoritesStoreTests` を付けて実行。
Expected: `FavoritesStore` が存在しないためビルド失敗（`error: cannot find 'FavoritesStore'`）。

- [ ] **Step 3: FavoritesStore を実装する**

`Kanverta/Services/FavoritesStore.swift` を新規作成:

```swift
import Foundation
import SwiftData
import WidgetKit
import OSLog

/// お気に入りペアの登録・解除・ウィジェット同期を一手に引き受ける。
/// ConvertScreen の★トグルと FavoritesListView の両方がここを通ることで、
/// どの経路の変更でもウィジェット同期が漏れない。
@MainActor
struct FavoritesStore {
    let modelContext: ModelContext

    func isFavorite(from: String, to: String) -> Bool {
        !matches(from: from, to: to).isEmpty
    }

    func add(from: String, to: String) {
        let maxOrder = allFavorites().map(\.displayOrder).max() ?? -1
        let favorite = FavoriteConversion(
            categoryKey: "currency",
            fromUnitSymbol: from,
            toUnitSymbol: to,
            displayOrder: maxOrder + 1
        )
        modelContext.insert(favorite)
        syncToWidget()
    }

    /// 「+」シート経由で同一ペアが重複登録されていても、まとめて全部消す。
    func removeAll(from: String, to: String) {
        for favorite in matches(from: from, to: to) {
            modelContext.delete(favorite)
        }
        syncToWidget()
    }

    /// - Returns: トグル後に登録済みなら true
    @discardableResult
    func toggle(from: String, to: String) -> Bool {
        if isFavorite(from: from, to: to) {
            removeAll(from: from, to: to)
            return false
        }
        add(from: from, to: to)
        return true
    }

    func clearAll() {
        for favorite in allFavorites() {
            modelContext.delete(favorite)
        }
        syncToWidget()
    }

    func syncToWidget() {
        let shared = allFavorites().map { fav in
            SharedFavorite(
                id: fav.id,
                fromCurrency: fav.fromUnitSymbol,
                toCurrency: fav.toUnitSymbol,
                rate: fav.cachedRate
            )
        }
        WidgetDataService.saveFavorites(shared)
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - Private

    private func matches(from: String, to: String) -> [FavoriteConversion] {
        let predicate = #Predicate<FavoriteConversion> {
            $0.categoryKey == "currency" &&
            $0.fromUnitSymbol == from &&
            $0.toUnitSymbol == to
        }
        return fetch(FetchDescriptor(predicate: predicate))
    }

    private func allFavorites() -> [FavoriteConversion] {
        fetch(FetchDescriptor<FavoriteConversion>())
    }

    private func fetch(_ descriptor: FetchDescriptor<FavoriteConversion>) -> [FavoriteConversion] {
        do {
            return try modelContext.fetch(descriptor)
        } catch {
            Logger.data.error("FavoritesStore fetch failed: \(error.localizedDescription)")
            return []
        }
    }
}
```

- [ ] **Step 4: テストが通ることを確認**

Step 2 と同じコマンド。Expected: `Executed 6 tests, with 0 failures` 相当 + `TEST SUCCEEDED`。

- [ ] **Step 5: コミット**

```bash
git add Kanverta/Services/FavoritesStore.swift KanvertaTests/Services/FavoritesStoreTests.swift Kanverta.xcodeproj
git commit -m "feat: お気に入りの登録・解除・同期を FavoritesStore に集約"
```

---

### Task 2: FavoritesListView 抽出と HistorySheet のタブ化

**Files:**
- Modify+Rename: `Kanverta/Views/Convert/FavoritesSheet.swift` → `Kanverta/Views/Convert/FavoritesListView.swift`
- Modify: `Kanverta/Views/Convert/HistorySheet.swift`
- Modify: `Kanverta/Views/Convert/ConvertScreen.swift`（sheet 部分のみ。★トグルは Task 3）

**Interfaces:**
- Consumes: Task 1 の `FavoritesStore`
- Produces: `FavoritesListView(onSelect: ((_ from: String, _ to: String) -> Void)?)`、`HistorySheet.Tab`（`.history` / `.favorites`）、`HistorySheet(initialTab:onSelect:onSelectFavorite:)`。Task 3 の★長押しは `showFavorites = true` → `.sheet` で `HistorySheet(initialTab: .favorites, ...)` を開く。

- [ ] **Step 1: FavoritesSheet を FavoritesListView にリネーム・改修する**

```bash
git mv Kanverta/Views/Convert/FavoritesSheet.swift Kanverta/Views/Convert/FavoritesListView.swift
```

ファイル内で行う変更（`AddFavoritePairSheet` と `favoriteRow` / `moveFavorites` / `deleteFavorites` の中身は現状維持）:

1. `struct FavoritesSheet` → `struct FavoritesListView` に改名。`#Preview` も追随
2. `NavigationStack { ... }` のラッパーを外し、body 直下を `Group {（空状態 or favoritesList）}` にする。`navigationTitle` / `navigationBarTitleDisplayMode` / 「Done」の `ToolbarItem` を削除（HistorySheet 側が持つ）。`EditButton` と「+」の `ToolbarItemGroup(placement: .topBarLeading)`、`confirmationDialog`、`showAddSheet` の `.sheet` は FavoritesListView に残す（タブ選択中のみ表示される）
3. private ヘルパーを `FavoritesStore` 呼び出しに置換:

```swift
    private var store: FavoritesStore { FavoritesStore(modelContext: modelContext) }

    private func moveFavorites(from source: IndexSet, to destination: Int) {
        var ordered = favorites.sorted { $0.displayOrder < $1.displayOrder }
        ordered.move(fromOffsets: source, toOffset: destination)
        for (index, item) in ordered.enumerated() {
            item.displayOrder = index
        }
        store.syncToWidget()
    }

    private func deleteFavorites(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(favorites[index])
        }
        store.syncToWidget()
    }
```

`addFavorite(from:to:)` の呼び出し箇所（`AddFavoritePairSheet` のコールバックと空状態の `action:`）は `store.add(from:to:)` に、`clearAll()` は `store.clearAll()` に置換し、旧 `addFavorite` / `clearAll` / `syncFavoritesToWidget` メソッドと `import WidgetKit` を削除する。

- [ ] **Step 2: HistorySheet にセグメントを追加する**

`HistorySheet.swift` の struct 冒頭を次の形にする（既存の `@Query` / `@State` / `filteredHistory` は維持）:

```swift
struct HistorySheet: View {
    enum Tab: Hashable { case history, favorites }

    var onSelect: ((_ from: String, _ to: String, _ amount: Double) -> Void)?
    var onSelectFavorite: ((_ from: String, _ to: String) -> Void)?

    @State private var selectedTab: Tab

    init(
        initialTab: Tab = .history,
        onSelect: ((_ from: String, _ to: String, _ amount: Double) -> Void)? = nil,
        onSelectFavorite: ((_ from: String, _ to: String) -> Void)? = nil
    ) {
        _selectedTab = State(initialValue: initialTab)
        self.onSelect = onSelect
        self.onSelectFavorite = onSelectFavorite
    }
```

body の `NavigationStack` 直下を次の構造にする:

```swift
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $selectedTab) {
                    Text(String(localized: "nav.history")).tag(Tab.history)
                    Text(String(localized: "nav.favorites")).tag(Tab.favorites)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 8)

                switch selectedTab {
                case .history:
                    historyContent
                case .favorites:
                    FavoritesListView(onSelect: onSelectFavorite)
                }
            }
            .navigationTitle(selectedTab == .history
                ? String(localized: "nav.history")
                : String(localized: "nav.favorites"))
            .navigationBarTitleDisplayMode(.inline)
            ...（既存の confirmationDialog / export 系 modifier はそのまま）
        }
```

`historyContent` は既存の `Group {（空状態 or historyList）}` を private var に切り出し、**`.searchable` はこの `historyContent` に移す**（お気に入りタブに検索バーを出さないため）。既存 toolbar のごみ箱/共有の `ToolbarItem` は `if selectedTab == .history` で囲む（「Done」はタブ共通で維持）。`String(localized:)` はリテラルキーが必要なため、`navigationTitle` は上記のとおり三項演算子をキーの外に出した形で書くこと。

- [ ] **Step 3: ConvertScreen の sheet を差し替える**

`ConvertScreen.swift` の2箇所（`showHistory` / `showFavorites` の `.sheet`）:

```swift
            .sheet(isPresented: $showHistory) {
                HistorySheet(
                    onSelect: { from, to, amount in
                        viewModel.batchUpdate(
                            from: from,
                            to: to,
                            amount: String(format: "%.2f", amount)
                        )
                    },
                    onSelectFavorite: { from, to in
                        viewModel.batchUpdate(from: from, to: to)
                    }
                )
            }
```

```swift
            .sheet(isPresented: $showFavorites) {
                HistorySheet(
                    initialTab: .favorites,
                    onSelect: { from, to, amount in
                        viewModel.batchUpdate(
                            from: from,
                            to: to,
                            amount: String(format: "%.2f", amount)
                        )
                    },
                    onSelectFavorite: { from, to in
                        viewModel.batchUpdate(from: from, to: to)
                    }
                )
            }
```

- [ ] **Step 4: ビルドと既存テストが通ることを確認**

```bash
xcodegen generate
```

Global Constraints のテストコマンドを実行。Expected: `TEST SUCCEEDED`（このタスクはビュー変更なので既存スイートの無回帰が合格条件）。

- [ ] **Step 5: コミット**

```bash
git add -A
git commit -m "feat: お気に入り一覧を履歴シートのタブに統合"
```

---

### Task 3: ★トグルとローカライズ

**Files:**
- Modify: `Kanverta/Views/Convert/ConvertScreen.swift`（toolbar の★ボタン。現在は `Button { showFavorites = true } label: { Image(systemName: "star.fill") ... }`）
- Modify: `Kanverta/Resources/{en,ja,zh-Hans,ko,es,fr,de,pt-BR}.lproj/Localizable.strings`

**Interfaces:**
- Consumes: Task 1 の `FavoritesStore.toggle(from:to:)`、Task 2 の `showFavorites`（お気に入りタブで開く sheet）
- Produces: なし（最終タスク手前の UI 仕上げ）

- [ ] **Step 1: 8言語にアクセシビリティ文言を追加する**

各 `Localizable.strings` の `accessibility.` キー群の並びに追加:

en:
```
"accessibility.favoriteToggle.add" = "Add to favorites";
"accessibility.favoriteToggle.remove" = "Remove from favorites";
"accessibility.favoriteToggle.hint" = "Long press to show the favorites list";
```

ja:
```
"accessibility.favoriteToggle.add" = "お気に入りに登録";
"accessibility.favoriteToggle.remove" = "お気に入りから削除";
"accessibility.favoriteToggle.hint" = "長押しで一覧を表示";
```

zh-Hans:
```
"accessibility.favoriteToggle.add" = "添加到收藏";
"accessibility.favoriteToggle.remove" = "从收藏中移除";
"accessibility.favoriteToggle.hint" = "长按显示收藏列表";
```

ko:
```
"accessibility.favoriteToggle.add" = "즐겨찾기에 추가";
"accessibility.favoriteToggle.remove" = "즐겨찾기에서 제거";
"accessibility.favoriteToggle.hint" = "길게 눌러 목록 표시";
```

es:
```
"accessibility.favoriteToggle.add" = "Añadir a favoritos";
"accessibility.favoriteToggle.remove" = "Quitar de favoritos";
"accessibility.favoriteToggle.hint" = "Mantén pulsado para ver la lista";
```

fr:
```
"accessibility.favoriteToggle.add" = "Ajouter aux favoris";
"accessibility.favoriteToggle.remove" = "Retirer des favoris";
"accessibility.favoriteToggle.hint" = "Appui long pour afficher la liste";
```

de:
```
"accessibility.favoriteToggle.add" = "Zu Favoriten hinzufügen";
"accessibility.favoriteToggle.remove" = "Aus Favoriten entfernen";
"accessibility.favoriteToggle.hint" = "Für die Liste gedrückt halten";
```

pt-BR:
```
"accessibility.favoriteToggle.add" = "Adicionar aos favoritos";
"accessibility.favoriteToggle.remove" = "Remover dos favoritos";
"accessibility.favoriteToggle.hint" = "Toque e segure para ver a lista";
```

検証:

```bash
plutil -lint Kanverta/Resources/*.lproj/Localizable.strings
grep -c "accessibility.favoriteToggle.hint" Kanverta/Resources/*.lproj/Localizable.strings | grep -c ":1"
```

Expected: 全ファイル OK、2つ目のコマンドが `8`。

- [ ] **Step 2: ★をトグルに置き換える**

ConvertScreen に favorites の `@Query` を追加（既存 `@State` 群の近く）:

```swift
    @Query private var favoriteConversions: [FavoriteConversion]
```

toolbar の既存★ボタン:

```swift
                        Button { showFavorites = true } label: {
                            Image(systemName: "star.fill")
                                .foregroundStyle(Color.kanvertaAmber)
                        }
                        .accessibilityLabel(String(localized: "nav.favorites"))
```

を次に置き換える:

```swift
                        favoriteToggle
```

そして private var を追加（`fromCard` の近くの `// MARK:` 群に配置）:

```swift
    // MARK: - Favorite Toggle

    /// タップ=今のペアを登録/解除、長押し=一覧。Button だと長押し成立後の
    /// 指離しでもタップが発火して二重動作になるため、Image + 2ジェスチャで組む。
    private var favoriteToggle: some View {
        let isFavorited = favoriteConversions.contains {
            $0.categoryKey == "currency" &&
            $0.fromUnitSymbol == viewModel.fromCurrency &&
            $0.toUnitSymbol == viewModel.toCurrency
        }
        return Image(systemName: isFavorited ? "star.fill" : "star")
            .foregroundStyle(Color.kanvertaAmber)
            .contentTransition(.symbolEffect(.replace))
            .onTapGesture {
                let nowFavorited = FavoritesStore(modelContext: modelContext).toggle(
                    from: viewModel.fromCurrency,
                    to: viewModel.toCurrency
                )
                if nowFavorited {
                    HapticManager.notification(.success)
                } else {
                    HapticManager.impact(.medium)
                }
            }
            .onLongPressGesture(minimumDuration: 0.4) {
                showFavorites = true
            }
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(isFavorited
                ? String(localized: "accessibility.favoriteToggle.remove")
                : String(localized: "accessibility.favoriteToggle.add"))
            .accessibilityHint(String(localized: "accessibility.favoriteToggle.hint"))
            .accessibilityAction(named: String(localized: "nav.favorites")) {
                showFavorites = true
            }
    }
```

- [ ] **Step 3: ビルドと既存テストが通ることを確認**

Global Constraints のテストコマンドを実行。Expected: `TEST SUCCEEDED`（トグルのロジックは Task 1 のテストが担保。ここはビューの配線のみ）。

- [ ] **Step 4: コミット**

```bash
git add Kanverta/Views/Convert/ConvertScreen.swift Kanverta/Resources
git commit -m "feat: ★を今のペアのお気に入りトグルにする（長押しで一覧）"
```

---

### Task 4: 統合確認

**Files:** なし（検証のみ）

**Interfaces:**
- Consumes: Task 1〜3 の成果すべて

- [ ] **Step 1: フルスイートを実行**

Global Constraints のテストコマンド（`-only-testing` を外して KanvertaTests 全体）。
Expected: 474 件程度（468 + FavoritesStoreTests 6 件）、0 failures、`TEST SUCCEEDED`。

- [ ] **Step 2: シミュレータで目視確認**

```bash
xcodebuild -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 16' -configuration Debug build 2>&1 | tail -3
APP=$(find ~/Library/Developer/Xcode/DerivedData -name "Kanverta.app" -path "*Debug-iphonesimulator*" | head -1)
xcrun simctl install "iPhone 16" "$APP"
xcrun simctl launch "iPhone 16" com.kanverta.app
```

確認内容:
1. 起動直後、未登録ペアで★が縁取り表示（`star`）
2. ★タップ → 塗りつぶしに変わる。もう一度タップ → 縁取りに戻る
3. ★長押し → お気に入りタブが選択された履歴シートが開く
4. 時計アイコン → 履歴タブで開き、セグメントでお気に入りに切替できる
5. お気に入りタブの「+」から任意ペアを追加でき、行タップでそのペアが適用される
6. お気に入り行のスワイプ削除・並べ替え・全削除が従来どおり動く

スクリーンショットを 1（縁取り）と 2（塗りつぶし）で撮る。

- [ ] **Step 3: 実機確認の準備（ユーザーへ引き渡し）**

実機ビルド・インストールはユーザーの確認フェーズで行う（前回と同じ手順: Debug 構成 + devicectl）。ハプティクスはシミュレータで検証できないため、実機確認項目として明記して引き渡す。
