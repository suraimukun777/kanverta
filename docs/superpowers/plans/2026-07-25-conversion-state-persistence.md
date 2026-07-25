# 換算状態の永続化 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 換算画面の通貨ペアを永続化し、GPS による無断上書きを「国が変わったとき1回だけの提案」に置き換える。

**Architecture:** `ConversionStateStoring` プロトコルで永続化の窓口を1つに絞り、本番は App Group の UserDefaults、テストはメモリ実装を注入する。通貨ペアは `CurrencyPair` として**1つの値にまとめて保存**するため、部分的に書き込まれた壊れた状態が原理的に発生しない。GPS は `ConvertViewModel` 上の提案状態に変換され、`ConvertScreen` がバナーとして描画する。

**Tech Stack:** Swift 5.9 / SwiftUI / SwiftData / XCTest / XcodeGen 2.44.1

**元仕様:** `docs/superpowers/specs/2026-07-25-conversion-state-persistence-design.md`

> **仕様からの設計変更**: 仕様 5.3 では `lastFromCurrency` / `lastToCurrency` の2キーを保存順で制御する想定だったが、2キーへの書き込みは非アトミックであり、その間にプロセスが落ちると同一通貨ペアが残る。本計画では `CurrencyPair` 型で1キーにまとめ、この窓自体を消す。

## Global Constraints

- **Swift バージョン**: 5.9。デプロイターゲット iOS 17.0
- **テストフレームワーク**: XCTest（Swift Testing ではない）。`@testable import Kanverta`、ViewModel のテストは `@MainActor final class ... : XCTestCase`
- **ローカライズ**: UI 文字列は必ず `String(localized:)`。追加・削除は **8言語すべて**に適用する — `en`, `ja`, `zh-Hans`, `ko`, `es`, `fr`, `de`, `pt-BR`（`Kanverta/Resources/<lang>.lproj/Localizable.strings`）
- **定数**: マジック文字列は `SharedConstants` / `AppConstants` に集約。ハードコード禁止
- **@MainActor**: `ConvertViewModel` と `LocationService` は `@MainActor`。冗長な `MainActor.run` は書かない
- **ファイル追加後は必ず `xcodegen generate`** を実行する。XcodeGen がソースを走査するため、実行しないと新規ファイルがターゲットに含まれない
- **⚠️ 合格基準に注意**: このリポジトリの既存スイートは**もともと赤**である。実測ベースラインは **387件中39件が失敗**（`OCRServiceTests` / `OCRServiceExtendedTests` / `CurrencyServiceStaticTests` の3スイート。4/3 の DataScanner 移行にテストが追随していないため。別途対応予定）。したがって `** TEST FAILED **` の表示自体は想定内であり、**判定は「失敗が39件を超えていないか」「失敗スイートがこの3つ以外に増えていないか」で行う**。「0件失敗」を目指して既存テストを触ってはいけない。

  > **C6（M10）この制約の例外を1件記録する**: 到達不能になった旧OCRサブシステムを削除したコミット（`c408e4f`）で、上記の失敗3スイートのうち `CurrencyServiceStaticTests`（`ServiceTests.swift` 内）の `testCurrencyRegionsHasPopularGroup` を直接修正した。このテストはグループ名をハードコードの `"Popular"` と比較しており、実装が `String(localized: "region.popular")` で生成する以上、日本語ロケールでは必ず落ちる**テスト側のバグ**だった（実装側の不具合ではない）。この1件が残り39件中最後の失敗であり、OCR系2スイート（`OCRServiceTests` / `OCRServiceExtendedTests`）の削除と合わせて372件0失敗に到達した。「触ってはいけない」の意図は実装まわりの回帰を隠すことの防止であり、ローカライズ追随漏れというテスト自体の欠陥を直すこととは別物と判断し、計画外だが妥当な例外として実施した。

### 共通コマンド

```bash
# プロジェクト生成（ファイル追加・project.yml 変更のたび）
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && xcodegen generate

# テスト実行（シミュレータ iPhone 16 / iOS 18.6 は作成済み）
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16'
```

特定テストのみ実行する場合は `-only-testing:KanvertaTests/<ClassName>/<methodName>` を付ける。

---

### Task 1: 状態ストアの導入

**Files:**
- Create: `Kanverta/Services/ConversionStateStore.swift`
- Create: `KanvertaTests/Mocks/ConversionStateStoreMocks.swift`
- Modify: `Shared/SharedConstants.swift`（`WidgetKey` enum の閉じ括弧の後）
- Test: `KanvertaTests/Services/ConversionStateStoreTests.swift`

**Interfaces:**
- Produces: `struct CurrencyPair: Equatable` — `let from: String`, `let to: String`, メンバーワイズ init
- Produces: `protocol ConversionStateStoring: AnyObject` — `var lastCurrencyPair: CurrencyPair? { get set }`, `var lastSuggestedCountryCode: String? { get set }`
- Produces: `final class UserDefaultsConversionStateStore: ConversionStateStoring` — `init(defaults: UserDefaults? = nil)`
- Produces: `final class InMemoryConversionStateStore: ConversionStateStoring` — `init(lastCurrencyPair:lastSuggestedCountryCode:)`（テスト専用）
- Produces: `final class RecordingConversionStateStore: ConversionStateStoring` — `var writtenPairs: [CurrencyPair]`（テスト専用）
- Produces: `SharedConstants.StateKey.lastCurrencyPair` / `.lastSuggestedCountryCode`

`AnyObject` 制約は必須。`ConvertViewModel` が `let` で保持したまま値を書き換えるため、参照型である必要がある。

ゲッターは `from != to` を検証する。壊れた値や将来の書き込みバグがあっても、同一通貨ペアが復元されることはない。

- [ ] **Step 1: SharedConstants にキーを追加**

`Shared/SharedConstants.swift` の `WidgetKey` enum の閉じ括弧の後、`SharedConstants` の閉じ括弧の前に追加:

```swift
    /// UserDefaults keys for persisted conversion state (App Group).
    enum StateKey {
        static let lastCurrencyPair = "state.lastCurrencyPair"
        static let lastSuggestedCountryCode = "state.lastSuggestedCountryCode"
    }
```

- [ ] **Step 2: 失敗するテストを書く**

`KanvertaTests/Services/ConversionStateStoreTests.swift` を新規作成:

```swift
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
}
```

- [ ] **Step 3: テストが失敗することを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && xcodegen generate && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests/ConversionStateStoreTests 2>&1 | tail -20
```

期待: コンパイルエラー `cannot find 'UserDefaultsConversionStateStore' in scope`

- [ ] **Step 4: 本番実装を書く**

`Kanverta/Services/ConversionStateStore.swift` を新規作成:

```swift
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
            defaults.set([newValue.from, newValue.to], forKey: SharedConstants.StateKey.lastCurrencyPair)
        }
    }

    var lastSuggestedCountryCode: String? {
        get { defaults.string(forKey: SharedConstants.StateKey.lastSuggestedCountryCode) }
        set { defaults.set(newValue, forKey: SharedConstants.StateKey.lastSuggestedCountryCode) }
    }
}
```

- [ ] **Step 5: テスト用のモックを書く**

`KanvertaTests/Mocks/ConversionStateStoreMocks.swift` を新規作成:

```swift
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
```

`init` 内の代入ではプロパティオブザーバが発火しないため、初期値は `writtenPairs` に記録されない。記録されるのは実際の書き込みだけになる。

- [ ] **Step 6: テストが通ることを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && xcodegen generate && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests/ConversionStateStoreTests 2>&1 | tail -20
```

期待: 新規6件がパス。スイート全体は `** TEST FAILED **` と出るが、それは既存の39件（OCR系3スイート）によるもので想定内。判定は「失敗が39件を超えていないこと」。

- [ ] **Step 7: コミット**

```bash
git add Kanverta/Services/ConversionStateStore.swift \
        KanvertaTests/Mocks/ConversionStateStoreMocks.swift \
        KanvertaTests/Services/ConversionStateStoreTests.swift \
        Shared/SharedConstants.swift Kanverta.xcodeproj
git commit -m "feat: 換算状態を保存する ConversionStateStore を追加"
```

---

### Task 2: 起動時の通貨ペア復元

**Files:**
- Modify: `Kanverta/ViewModels/ConvertViewModel.swift:58`（ストアのプロパティを追加）、`:70-77`（2つの init を置換）
- Test: `KanvertaTests/ViewModels/ConvertViewModelTests.swift`（クラス末尾に追記）

**Interfaces:**
- Consumes: `CurrencyPair`, `ConversionStateStoring`, `InMemoryConversionStateStore`（Task 1）
- Produces: `ConvertViewModel.init(modelContainer:stateStore:)` と `init(service:stateStore:)` — どちらも `stateStore` にデフォルト値 `UserDefaultsConversionStateStore()` を持つため、既存の呼び出し側は無変更で通る
- Produces: `private func restoreCurrencyPair()`

初回起動の既定ペアは **「to = 端末地域の通貨、from = USD（地域通貨が USD なら EUR）」**。日本の端末では `USD → JPY` となり現行の挙動と一致する。`Locale.currencyCode(forRegionCode:)` は未知の地域に対して `"USD"` を返すため（`Locale+CountryInfo.swift:102`）、空文字チェックは不要。

**⚠️ 既存テストの隔離が必須**: `ConvertViewModelTests.setUp()`（24行目）は `ConvertViewModel(modelContainer: container)` を引数なしで呼ぶため、放置すると既定の `UserDefaultsConversionStateStore()` が**実機の App Group UserDefaults** を読み書きする。既存の `testInitialState`（155-156行目）、`testBatchUpdatePartialFrom`（178行目）、`testBatchUpdatePartialTo`（184行目）は開始ペアが `USD`/`JPY` であることを前提にしているため、他のテストが書き込んだ値を拾って**実行順に依存して落ちる**ようになる。Step 1 で `setUp` にメモリストアを注入して隔離する。

- [ ] **Step 1: 既存テストを実 UserDefaults から隔離する**

`KanvertaTests/ViewModels/ConvertViewModelTests.swift` の `setUp()`（24行目）で ViewModel を生成している行を置き換える:

```swift
        vm = ConvertViewModel(
            modelContainer: container,
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
            )
        )
```

既存テストが前提とする `USD` / `JPY` の開始状態がそのまま維持され、かつテストが実 UserDefaults を汚さなくなる。

- [ ] **Step 2: 失敗するテストを書く**

`KanvertaTests/ViewModels/ConvertViewModelTests.swift` の末尾（クラスの閉じ括弧の直前）に追記:

```swift
    // MARK: - State Restoration

    func testRestoresSavedCurrencyPair() {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "EUR", to: "GBP")
        )
        let restored = ConvertViewModel(modelContainer: container, stateStore: store)

        XCTAssertEqual(restored.fromCurrency, "EUR")
        XCTAssertEqual(restored.toCurrency, "GBP")
    }

    func testFallsBackToRegionWhenStoreIsEmpty() {
        let store = InMemoryConversionStateStore()
        let fresh = ConvertViewModel(modelContainer: container, stateStore: store)

        let region = Locale.current.region?.identifier ?? "US"
        let home = Locale.currencyCode(forRegionCode: region)

        XCTAssertEqual(fresh.toCurrency, home)
        XCTAssertEqual(fresh.fromCurrency, home == "USD" ? "EUR" : "USD")
        XCTAssertNotEqual(fresh.fromCurrency, fresh.toCurrency)
    }

    func testRestorationDoesNotClearSavedPair() {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "CHF", to: "SEK")
        )
        _ = ConvertViewModel(modelContainer: container, stateStore: store)

        XCTAssertEqual(store.lastCurrencyPair, CurrencyPair(from: "CHF", to: "SEK"))
    }
```

- [ ] **Step 3: テストが失敗することを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests/ConvertViewModelTests/testRestoresSavedCurrencyPair 2>&1 | tail -20
```

期待: コンパイルエラー `extra argument 'stateStore' in call`

- [ ] **Step 4: ストアのプロパティと復元処理を実装**

`ConvertViewModel.swift` の `private let service: CurrencyServiceProtocol`（58行目）の直後に追加:

```swift
    private let stateStore: ConversionStateStoring
```

`init` 2つ（70-77行目）を置き換え:

```swift
    init(
        modelContainer: ModelContainer,
        stateStore: ConversionStateStoring = UserDefaultsConversionStateStore()
    ) {
        self.service = DIContainer.shared.resolveOptional(CurrencyServiceProtocol.self)
            ?? CurrencyService(modelContainer: modelContainer)
        self.stateStore = stateStore
        restoreCurrencyPair()
    }

    init(
        service: CurrencyServiceProtocol,
        stateStore: ConversionStateStoring = UserDefaultsConversionStateStore()
    ) {
        self.service = service
        self.stateStore = stateStore
        restoreCurrencyPair()
    }

    /// Restores the last-used pair, or derives a sensible default on first launch.
    ///
    /// Property observers do not fire during initialization, so assigning
    /// `fromCurrency` / `toCurrency` here does not schedule a conversion.
    private func restoreCurrencyPair() {
        if let pair = stateStore.lastCurrencyPair {
            fromCurrency = pair.from
            toCurrency = pair.to
            return
        }

        // First launch: convert a foreign currency into the device's home currency.
        let region = Locale.current.region?.identifier ?? "US"
        let home = Locale.currencyCode(forRegionCode: region)
        toCurrency = home
        fromCurrency = (home == "USD") ? "EUR" : "USD"
    }
```

**逸脱3（実装時に反証・`4b81ee5`）**: 上のコメント「プロパティオブザーバは `init` 内の代入では発火しない」は誤り。それが成り立つのは `init` 本体の**直接代入**だけで、`restoreCurrencyPair()` のように `init` から呼ばれるメソッド内の代入では（呼ばれる時点で `self` は完全初期化済みのため）`didSet` が実際に発火する。実装では代わりに次の形にし、`isBatchUpdate` フラグで発火後の副作用（`scheduleConversion()`）を抑制した（`batchUpdate()` と同じパターン）:

```swift
    /// Restores the last-used pair, or derives a sensible default on first
    /// launch or when the saved pair no longer resolves.
    ///
    /// This runs after `service`/`stateStore` are assigned, i.e. after
    /// `self` is fully initialized, so the `fromCurrency` / `toCurrency`
    /// property observers *do* fire here when the restored value differs
    /// from the compiled-in default. `isBatchUpdate` suppresses that,
    /// mirroring `batchUpdate()` below, so restoration never schedules a
    /// debounced conversion. The launch-time rate fetch is
    /// `fetchInitialRate()`, called from `ConvertScreen`.
    private func restoreCurrencyPair() {
        isBatchUpdate = true
        defer { isBatchUpdate = false }

        if let pair = stateStore.lastCurrencyPair { /* ... */ }
        // ...
    }
```

回帰テスト `testRestorationDoesNotWipeInitialRate`（`ConvertViewModelTests.swift`）がこの挙動を裏付ける。

- [ ] **Step 5: テストが通ることを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests/ConvertViewModelTests 2>&1 | tail -20
```

期待: `ConvertViewModelTests` が全て通ること（`testInitialState` を含む）。スイート全体の `** TEST FAILED **` は既存39件によるもので想定内。判定は「失敗が39件を超えていないこと」。

- [ ] **Step 6: コミット**

```bash
git add Kanverta/ViewModels/ConvertViewModel.swift KanvertaTests/ViewModels/ConvertViewModelTests.swift
git commit -m "feat: 起動時に前回の通貨ペアを復元する"
```

---

### Task 3: 通貨ペアの保存

**Files:**
- Modify: `Kanverta/ViewModels/ConvertViewModel.swift:17-28`（`didSet`）、`:111-118`（`batchUpdate`）、`:194-217`（`swapCurrencies`）、`:275` 付近（`persistCurrencyPair` を追加）
- Test: `KanvertaTests/ViewModels/ConvertViewModelTests.swift`（クラス末尾に追記）

**Interfaces:**
- Consumes: Task 2 の `stateStore` プロパティ、Task 1 の `CurrencyPair` と `RecordingConversionStateStore`
- Produces: `private func persistCurrencyPair()`

保存は **ペアが確定した時点でのみ**行う。`swapCurrencies()` は `isBatchUpdate = true` の中で `fromCurrency` → `toCurrency` の順に代入するため、`didSet` で無条件に保存すると中間状態が書き込まれてしまう。`didSet` では既存の `isBatchUpdate` ガードを通過した後に保存し、バッチ経路では末尾で1回だけ保存する。

- [ ] **Step 1: 失敗するテストを書く**

`KanvertaTests/ViewModels/ConvertViewModelTests.swift` の末尾に追記:

```swift
    // MARK: - State Persistence

    func testPickerChangePersistsPair() {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
        )
        let sut = ConvertViewModel(modelContainer: container, stateStore: store)

        sut.toCurrency = "EUR"

        XCTAssertEqual(store.lastCurrencyPair, CurrencyPair(from: "USD", to: "EUR"))
    }

    func testBatchUpdatePersistsPair() {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
        )
        let sut = ConvertViewModel(modelContainer: container, stateStore: store)

        sut.batchUpdate(from: "GBP", to: "CHF", amount: "10")

        XCTAssertEqual(store.lastCurrencyPair, CurrencyPair(from: "GBP", to: "CHF"))
    }

    func testSwapPersistsReversedPair() {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
        )
        let sut = ConvertViewModel(modelContainer: container, stateStore: store)

        sut.swapCurrencies()

        XCTAssertEqual(store.lastCurrencyPair, CurrencyPair(from: "JPY", to: "USD"))
    }

    func testSwapPersistsExactlyOnce() {
        // The ordering property: persisting at the end of the batch produces
        // one write. Persisting inside both didSet observers would produce two,
        // the first of which is the intermediate state.
        let store = RecordingConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
        )
        let sut = ConvertViewModel(modelContainer: container, stateStore: store)

        sut.swapCurrencies()

        XCTAssertEqual(store.writtenPairs.count, 1, "書き込みは1回であるべき: \(store.writtenPairs)")
        XCTAssertFalse(
            store.writtenPairs.contains { $0.from == $0.to },
            "同一通貨ペアが保存された: \(store.writtenPairs)"
        )
    }

    func testAmountChangeDoesNotTouchStoredPair() {
        let store = RecordingConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
        )
        let sut = ConvertViewModel(modelContainer: container, stateStore: store)

        sut.inputAmount = "1234"

        XCTAssertTrue(store.writtenPairs.isEmpty, "金額の変更でペアを書き直す必要はない")
    }
```

- [ ] **Step 2: テストが失敗することを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests/ConvertViewModelTests/testPickerChangePersistsPair 2>&1 | tail -20
```

期待: FAIL — 保存されないため `lastCurrencyPair` が `USD → JPY` のまま

- [ ] **Step 3: 保存処理を実装**

`fromCurrency` / `toCurrency` の `didSet`（17-28行目）を置き換え。**保存はガードの後**に置く:

```swift
    var fromCurrency: String = "USD" {
        didSet {
            guard !isBatchUpdate, fromCurrency != oldValue else { return }
            persistCurrencyPair()
            scheduleConversion()
        }
    }
    var toCurrency: String = "JPY" {
        didSet {
            guard !isBatchUpdate, toCurrency != oldValue else { return }
            persistCurrencyPair()
            scheduleConversion()
        }
    }
```

`batchUpdate`（111-118行目）を置き換え:

```swift
    /// Update multiple properties at once without triggering multiple conversions.
    func batchUpdate(from: String? = nil, to: String? = nil, amount: String? = nil) {
        isBatchUpdate = true
        if let from { fromCurrency = from }
        if let to { toCurrency = to }
        if let amount { inputAmount = amount }
        isBatchUpdate = false
        persistCurrencyPair()
        scheduleConversion()
    }
```

`swapCurrencies`（194-217行目）の `isBatchUpdate = false` の直後に1行追加:

```swift
        isBatchUpdate = false
        persistCurrencyPair()
        scheduleConversion()
```

`private func persistHistory`（275行目付近）の直前に追加:

```swift
    /// Persists the pair only once it is settled, never mid-update.
    private func persistCurrencyPair() {
        guard fromCurrency != toCurrency else { return }
        stateStore.lastCurrencyPair = CurrencyPair(from: fromCurrency, to: toCurrency)
    }
```

- [ ] **Step 4: テストが通ることを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests/ConvertViewModelTests 2>&1 | tail -20
```

期待: 失敗が39件のままで、OCR系3スイート以外に失敗が増えていないこと。`** TEST FAILED **` の表示自体は想定内。

- [ ] **Step 5: コミット**

```bash
git add Kanverta/ViewModels/ConvertViewModel.swift KanvertaTests/ViewModels/ConvertViewModelTests.swift
git commit -m "feat: 通貨ペアを確定時に保存する"
```

---

### Task 4: GPS を提案方式に変更

**Files:**
- Modify: `Kanverta/ViewModels/ConvertViewModel.swift:47-50`（GPS 状態）、`:225-243`（`applyGPSDetectedCurrency` と `markManualCurrencySelection` を置換）
- Modify: `Kanverta/Views/Convert/ConvertScreen.swift:106-122`（削除したメソッドの呼び出しを差し替え）
- Test: `KanvertaTests/ViewModels/ConvertViewModelTests.swift`（クラス末尾に追記）

削除するメソッドを `ConvertScreen` が呼んでいるため、**呼び出し側の修正まで含めて1タスク**とする。分割するとどちらの側もコンパイルできず、独立して検証できなくなる。バナーの描画は Task 5 に残す（この Task の完了時点では提案状態は保持されるが画面には出ない）。

**Interfaces:**
- Consumes: Task 1 の `stateStore.lastSuggestedCountryCode`
- Produces: `ConvertViewModel.suggestedCurrency: String?`（`private(set)`）
- Produces: `ConvertViewModel.suggestedCountryCode: String?`（`private(set)`）
- Produces: `func evaluateGPSDetection(countryCode: String, currencyCode: String)`
- Produces: `func acceptSuggestion()` / `func dismissSuggestion()`
- **削除**: `hasManuallySelectedCurrency`, `markManualCurrencySelection()`, `applyGPSDetectedCurrency(_:)`

`gpsDetectedCurrency` は残す。`ConvertScreen` の GPS インジケータ表示条件が参照している。

- [ ] **Step 1: 失敗するテストを書く**

`KanvertaTests/ViewModels/ConvertViewModelTests.swift` の末尾に追記:

```swift
    // MARK: - GPS Suggestion

    private func makeViewModel(
        pair: CurrencyPair = CurrencyPair(from: "USD", to: "JPY"),
        suggestedCountry: String? = nil
    ) -> (ConvertViewModel, InMemoryConversionStateStore) {
        let store = InMemoryConversionStateStore(
            lastCurrencyPair: pair,
            lastSuggestedCountryCode: suggestedCountry
        )
        return (ConvertViewModel(modelContainer: container, stateStore: store), store)
    }

    func testSuggestsWhenCountryIsNew() {
        let (sut, _) = makeViewModel()

        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")

        XCTAssertEqual(sut.suggestedCurrency, "EUR")
        XCTAssertEqual(sut.suggestedCountryCode, "FR")
        XCTAssertEqual(sut.toCurrency, "JPY", "提案しただけで勝手に切り替わってはいけない")
    }

    func testDoesNotSuggestForAlreadySuggestedCountry() {
        let (sut, _) = makeViewModel(suggestedCountry: "FR")

        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")

        XCTAssertNil(sut.suggestedCurrency)
    }

    func testDoesNotSuggestWhenCurrencyAlreadySelected() {
        let (sut, _) = makeViewModel(pair: CurrencyPair(from: "USD", to: "EUR"))

        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")

        XCTAssertNil(sut.suggestedCurrency)
    }

    func testAcceptingSuggestionSwitchesAndRecordsCountry() {
        let (sut, store) = makeViewModel()
        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")

        sut.acceptSuggestion()

        XCTAssertEqual(sut.toCurrency, "EUR")
        XCTAssertEqual(store.lastSuggestedCountryCode, "FR")
        XCTAssertNil(sut.suggestedCurrency)
        XCTAssertNil(sut.suggestedCountryCode)
    }

    func testAcceptingSuggestionPersistsNewPair() {
        let (sut, store) = makeViewModel()
        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")

        sut.acceptSuggestion()

        XCTAssertEqual(store.lastCurrencyPair, CurrencyPair(from: "USD", to: "EUR"))
    }

    func testDismissingSuggestionRecordsCountryWithoutSwitching() {
        let (sut, store) = makeViewModel()
        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")

        sut.dismissSuggestion()

        XCTAssertEqual(sut.toCurrency, "JPY")
        XCTAssertEqual(store.lastSuggestedCountryCode, "FR")
        XCTAssertNil(sut.suggestedCurrency)
    }

    func testSuggestsAgainAfterMovingToDifferentCountry() {
        let (sut, _) = makeViewModel()

        sut.evaluateGPSDetection(countryCode: "FR", currencyCode: "EUR")
        sut.dismissSuggestion()
        sut.evaluateGPSDetection(countryCode: "GB", currencyCode: "GBP")

        XCTAssertEqual(sut.suggestedCurrency, "GBP")
        XCTAssertEqual(sut.suggestedCountryCode, "GB")
    }
```

- [ ] **Step 2: テストが失敗することを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests/ConvertViewModelTests/testSuggestsWhenCountryIsNew 2>&1 | tail -20
```

期待: コンパイルエラー `value of type 'ConvertViewModel' has no member 'evaluateGPSDetection'`

- [ ] **Step 3: 実装する**

`ConvertViewModel.swift` の GPS セクション（47-50行目）を置き換え:

```swift
    // MARK: - GPS Detection

    private(set) var gpsDetectedCurrency: String?

    /// Currency proposed to the user, awaiting accept or dismiss.
    private(set) var suggestedCurrency: String?
    /// Country the pending suggestion came from.
    private(set) var suggestedCountryCode: String?
```

225-243行目の `applyGPSDetectedCurrency` と `markManualCurrencySelection` を丸ごと置き換え:

```swift
    // MARK: - GPS Currency Suggestion

    /// Evaluates a GPS reading and raises a suggestion at most once per country.
    ///
    /// The currency is never switched automatically — the user decides via
    /// `acceptSuggestion()` or `dismissSuggestion()`.
    func evaluateGPSDetection(countryCode: String, currencyCode: String) {
        gpsDetectedCurrency = currencyCode

        guard countryCode != stateStore.lastSuggestedCountryCode else { return }
        // 変換元と同じ通貨を提案すると、承諾時に from == to の無意味なペアになり、
        // persistCurrencyPair のガードに弾かれて保存も黙って失敗する。
        // 例: JPY→USD で使用中に日本を検出 → 承諾すると JPY→JPY
        guard currencyCode != toCurrency, currencyCode != fromCurrency else { return }

        suggestedCountryCode = countryCode
        suggestedCurrency = currencyCode
    }

    /// Applies the pending suggestion and stops proposing for that country.
    func acceptSuggestion() {
        guard let currency = suggestedCurrency else { return }
        finishSuggestion()
        toCurrency = currency
    }

    /// Discards the pending suggestion and stops proposing for that country.
    func dismissSuggestion() {
        finishSuggestion()
    }

    private func finishSuggestion() {
        if let country = suggestedCountryCode {
            stateStore.lastSuggestedCountryCode = country
        }
        suggestedCurrency = nil
        suggestedCountryCode = nil
    }
```

`private var hasManuallySelectedCurrency = false`（50行目）は上の置き換えで消えている。残っていれば削除する。

- [ ] **Step 4: ConvertScreen の呼び出し側を修正**

この時点で `ConvertScreen.swift` は削除済みのメソッドを呼んでおり、アプリターゲットがコンパイルできない。同じタスク内で直す。

`ConvertScreen.swift:106-117` の2つのピッカーシートから `viewModel.markManualCurrencySelection()` の行を削除:

```swift
            .sheet(isPresented: $showFromPicker) {
                CurrencyPickerSheet(selectedCode: viewModel.fromCurrency) { code in
                    viewModel.fromCurrency = code
                }
            }
            .sheet(isPresented: $showToPicker) {
                CurrencyPickerSheet(selectedCode: viewModel.toCurrency) { code in
                    viewModel.toCurrency = code
                }
            }
```

`ConvertScreen.swift:118-122` の `onChange` を置き換え。`LocationService.reverseGeocode` は国コードを先に設定し、通貨コードを解決できない場合は途中で `return` するため（`LocationService.swift:83-89`）、通貨コードの変化を監視するほうが安全:

```swift
            .onChange(of: locationService?.detectedCurrencyCode) { _, newValue in
                guard let currency = newValue,
                      let country = locationService?.detectedCountryCode else { return }
                withAnimation(.snappy) {
                    viewModel.evaluateGPSDetection(countryCode: country, currencyCode: currency)
                }
            }
```

- [ ] **Step 5: 削除したメソッドの参照が残っていないことを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
grep -rn "applyGPSDetectedCurrency\|markManualCurrencySelection\|hasManuallySelectedCurrency" \
  --include="*.swift" Kanverta/ KanvertaTests/ || echo "参照なし"
```

期待: `参照なし`。残っていれば削除する（既存テストが参照している可能性がある）。

- [ ] **Step 6: 全テストが通ることを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' 2>&1 | tail -25
```

期待: 失敗が39件のままで、OCR系3スイート以外に失敗が増えていないこと。

- [ ] **Step 7: コミット**

```bash
git add Kanverta/ViewModels/ConvertViewModel.swift \
        Kanverta/Views/Convert/ConvertScreen.swift \
        KanvertaTests/ViewModels/ConvertViewModelTests.swift
git commit -m "feat: GPS を自動切替から1回だけの提案に変更"
```

---

### Task 5: 提案バナーの表示

**Files:**
- Modify: `Kanverta/Views/Convert/ConvertScreen.swift:60-71`（`body` に挿入）、`:484` 付近（バナー定義を追加）
- Modify: `Kanverta/Resources/{en,ja,zh-Hans,ko,es,fr,de,pt-BR}.lproj/Localizable.strings`

**Interfaces:**
- Consumes: Task 4 の `suggestedCurrency` / `suggestedCountryCode` / `acceptSuggestion()` / `dismissSuggestion()`
- Consumes: `Locale.flagEmoji(forRegionCode:)`（`Locale+CountryInfo.swift:8`）
- Consumes: `Locale.countryName(forCode:)`（同 :4）— `Locale.current.localizedString(forRegionCode:)` を返すため、日本語端末では「フランス」のようにローカライズされた国名になる。解決できない場合のみコードをそのまま返す

- [ ] **Step 1: ローカライズ文字列を8言語に追加**

各 `Kanverta/Resources/<lang>.lproj/Localizable.strings` の末尾に追加。語順が言語で変わるため位置指定子 `%1$@` / `%2$@` を使う。

`en.lproj`:
```
"gps.suggestion %@ %@" = "Looks like you're in %1$@. Switch to %2$@?";
"gps.suggestion.switch" = "Switch";
"gps.suggestion.dismiss" = "Dismiss";
```

`ja.lproj`:
```
"gps.suggestion %@ %@" = "%1$@ にいるようです。%2$@ に切り替えますか?";
"gps.suggestion.switch" = "切り替える";
"gps.suggestion.dismiss" = "閉じる";
```

`zh-Hans.lproj`:
```
"gps.suggestion %@ %@" = "您似乎在%1$@。要切换到 %2$@ 吗？";
"gps.suggestion.switch" = "切换";
"gps.suggestion.dismiss" = "关闭";
```

`ko.lproj`:
```
"gps.suggestion %@ %@" = "%1$@에 계신 것 같습니다. %2$@(으)로 전환할까요?";
"gps.suggestion.switch" = "전환";
"gps.suggestion.dismiss" = "닫기";
```

`es.lproj`:
```
"gps.suggestion %@ %@" = "Parece que estás en %1$@. ¿Cambiar a %2$@?";
"gps.suggestion.switch" = "Cambiar";
"gps.suggestion.dismiss" = "Descartar";
```

`fr.lproj`:
```
"gps.suggestion %@ %@" = "Vous semblez être en %1$@. Passer à %2$@ ?";
"gps.suggestion.switch" = "Changer";
"gps.suggestion.dismiss" = "Ignorer";
```

`de.lproj`:
```
"gps.suggestion %@ %@" = "Sie scheinen in %1$@ zu sein. Zu %2$@ wechseln?";
"gps.suggestion.switch" = "Wechseln";
"gps.suggestion.dismiss" = "Schließen";
```

`pt-BR.lproj`:
```
"gps.suggestion %@ %@" = "Parece que você está em %1$@. Mudar para %2$@?";
"gps.suggestion.switch" = "Mudar";
"gps.suggestion.dismiss" = "Dispensar";
```

- [ ] **Step 2: バナーのビューを追加**

`ConvertScreen.swift` の `offlineBanner`（458-484行目）定義の直後に追加:

```swift
    // MARK: - GPS Suggestion Banner

    @ViewBuilder
    private var gpsSuggestionBanner: some View {
        if let currency = viewModel.suggestedCurrency,
           let country = viewModel.suggestedCountryCode {
            HStack(spacing: 8) {
                Text(Locale.flagEmoji(forRegionCode: country))
                    .font(.subheadline)

                Text(String(localized: "gps.suggestion \(Locale.countryName(forCode: country)) \(currency)"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                Spacer(minLength: 4)

                Button(String(localized: "gps.suggestion.switch")) {
                    withAnimation(.snappy) { viewModel.acceptSuggestion() }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.kanvertaAccent)
                .buttonStyle(.plain)

                Button {
                    withAnimation(.snappy) { viewModel.dismissSuggestion() }
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "gps.suggestion.dismiss"))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.kanvertaAccent.opacity(0.1))
                    .strokeBorder(Color.kanvertaAccent.opacity(0.3), lineWidth: 0.5)
            )
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }
```

- [ ] **Step 3: body にバナーを挿入**

`body` 内の `VStack`（60-71行目）で `toCard` の直後に1行追加:

```swift
                VStack(spacing: compact ? 6 : 10) {
                    fromCard
                    swapButton
                    toCard
                    gpsSuggestionBanner
                    multiCurrencySection
                    rateInfoSection
                    Spacer(minLength: 0)
                    numberPad
                    if AdManager.shared.isAdFree {
                        Spacer(minLength: 0)
                    }
                }
```

- [ ] **Step 4: ビルドとテストが通ることを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' 2>&1 | tail -25
```

期待: 失敗が39件のままで、OCR系3スイート以外に失敗が増えていないこと。`** TEST FAILED **` の表示自体は想定内。

- [ ] **Step 5: シミュレータで提案バナーを目視確認**

シミュレータの位置情報を提案が出る場所に設定してアプリを起動する。

```bash
# 例: パリ（EUR）。to が EUR 以外のときに提案が出る
xcrun simctl location "iPhone 16" set 48.8566,2.3522
```

期待: 換算カードの下に「フランス にいるようです。EUR に切り替えますか?」のバナーが表示される。「閉じる」を押すと消え、アプリを再起動しても再表示されないこと。

- [ ] **Step 6: コミット**

```bash
git add Kanverta/Views/Convert/ConvertScreen.swift Kanverta/Resources
git commit -m "feat: GPS 提案バナーを換算画面に追加"
```

---

### Task 6: 設定画面の通貨ピッカー削除と文言整理

**Files:**
- Modify: `Kanverta/Views/Convert/SettingsSheet.swift:45`（呼び出し）、`:181-212`（定義）
- Modify: `Kanverta/Models/UserPreferences.swift:32-33`
- Modify: `Kanverta/Resources/{en,ja,zh-Hans,ko,es,fr,de,pt-BR}.lproj/Localizable.strings`

**Interfaces:** なし（削除のみ）

`help.gps.body` は「新しい国に到着すると変換先の通貨が自動で切り替わります」と現行挙動を説明している。Task 4 で挙動が変わったため、8言語すべてで更新が必要。

`UserPreferences.baseCurrency` / `secondaryCurrency` は **削除しない**。`SchemaV1` が App Store 配信済みで `KanvertaMigrationPlan.stages` が空配列のため、フィールド削除には SchemaV2 とマイグレーションステージが必要になる。`KanvertaTests/Models/ModelTests.swift:114,132` がこの2フィールドの既定値を検証しているが、フィールドを残すのでテストはそのまま通る。

- [ ] **Step 1: currencySection の呼び出しと定義を削除**

`SettingsSheet.swift:45` の `currencySection` の行を削除する。

続いて `:181-212` の `currencySection` の定義を、直前の `// MARK: - Currency Section` コメント行を含めて削除する。

削除後に参照が残っていないことを確認:

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
grep -n "currencySection" Kanverta/Views/Convert/SettingsSheet.swift || echo "削除完了"
```

期待: `削除完了`

- [ ] **Step 2: 未使用になったローカライズキーを8言語から削除**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta
for f in Kanverta/Resources/*.lproj/Localizable.strings; do
  /usr/bin/sed -i '' '/^"settings\.currency"/d; /^"settings\.baseCurrency"/d; /^"settings\.secondaryCurrency"/d' "$f"
done
grep -rn "settings.baseCurrency\|settings.secondaryCurrency\|\"settings.currency\"" Kanverta/ || echo "削除完了"
```

期待: `削除完了`

- [ ] **Step 3: help.gps.body を8言語で更新**

各ファイルの `"help.gps.body"` の行を以下で置き換える。

`en.lproj`:
```
"help.gps.body" = "When you allow location access, the app detects the local currency based on where you are.\n\nWhen you arrive in a new country and open the app, it offers once to switch your target currency — it never switches on its own. You can enable this in Settings > Privacy > Location Services.";
```

`ja.lproj`:
```
"help.gps.body" = "位置情報のアクセスを許可すると、現在地に基づいて現地通貨が検出されます。\n\n新しい国に到着してアプリを開くと、変換先を現地通貨に切り替えるかどうかを1度だけ提案します。勝手に切り替わることはありません。設定 > プライバシー > 位置情報サービスで有効にできます。";
```

`zh-Hans.lproj`:
```
"help.gps.body" = "允许访问位置信息后，应用会根据您所在的位置检测当地货币。\n\n当您抵达新的国家并打开应用时，它会提示一次是否切换目标货币，绝不会自动切换。可在“设置”>“隐私”>“定位服务”中启用。";
```

`ko.lproj`:
```
"help.gps.body" = "위치 접근을 허용하면 현재 위치를 기준으로 현지 통화를 감지합니다.\n\n새로운 국가에 도착해 앱을 열면 대상 통화를 전환할지 한 번만 제안하며, 임의로 바꾸지 않습니다. 설정 > 개인정보 보호 > 위치 서비스에서 켤 수 있습니다.";
```

`es.lproj`:
```
"help.gps.body" = "Si permites el acceso a la ubicación, la app detecta la moneda local según dónde estés.\n\nCuando llegues a un país nuevo y abras la app, te propondrá una sola vez cambiar la moneda de destino; nunca lo hace por su cuenta. Puedes activarlo en Ajustes > Privacidad > Localización.";
```

`fr.lproj`:
```
"help.gps.body" = "Si vous autorisez l'accès à la localisation, l'app détecte la devise locale selon l'endroit où vous êtes.\n\nÀ votre arrivée dans un nouveau pays, l'app propose une seule fois de changer la devise cible ; elle ne change jamais d'elle-même. Activez-le dans Réglages > Confidentialité > Service de localisation.";
```

`de.lproj`:
```
"help.gps.body" = "Wenn Sie den Standortzugriff erlauben, erkennt die App anhand Ihres Aufenthaltsorts die lokale Währung.\n\nWenn Sie in einem neuen Land ankommen und die App öffnen, schlägt sie einmalig vor, die Zielwährung zu wechseln – sie wechselt nie von selbst. Aktivierbar unter Einstellungen > Datenschutz > Ortungsdienste.";
```

`pt-BR.lproj`:
```
"help.gps.body" = "Ao permitir o acesso à localização, o app detecta a moeda local com base em onde você está.\n\nQuando você chega a um novo país e abre o app, ele sugere uma única vez trocar a moeda de destino — nunca troca sozinho. Ative em Ajustes > Privacidade > Serviços de Localização.";
```

- [ ] **Step 4: UserPreferences に死にフィールドのコメントを追加**

`UserPreferences.swift:32-33` を置き換え:

```swift
    /// - Warning: Dead field. Nothing reads this since the settings currency
    ///   pickers were removed; the conversion screen uses
    ///   `ConversionStateStore` instead. `init` below still assigns it, but no
    ///   consumer exists. Kept because `SchemaV1` is already shipped and
    ///   removing it would require a SchemaV2 migration stage. Delete when
    ///   SchemaV2 is introduced.
    var baseCurrency: String = "USD"
    /// - Warning: Dead field. See `baseCurrency`.
    var secondaryCurrency: String = "JPY"
```

`init` 内の `self.baseCurrency = currencyForRegion(regionCode)`（42行目）はそのまま残す。削除するとフィールドの既定値検証テスト（`ModelTests.swift:132`）が落ちる。

- [ ] **Step 5: 全テストが通ることを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' 2>&1 | tail -25
```

期待: 失敗が39件のままで、OCR系3スイート以外に失敗が増えていないこと。`** TEST FAILED **` の表示自体は想定内。

- [ ] **Step 6: コミット**

```bash
git add Kanverta/Views/Convert/SettingsSheet.swift Kanverta/Models/UserPreferences.swift Kanverta/Resources
git commit -m "refactor: 設定の通貨ピッカーを削除しヘルプ文言を実挙動に合わせる"
```

---

### Task 7: 実機デバッグ用の署名設定

**Files:**
- Modify: `project.yml:25-31`

**Interfaces:** なし

**前提条件（人手が必要）**: `ぼくのiPhone`（UDID `00008110-000604EC36BA401E`, iOS 18.7.8）を Mac に USB 接続し、端末側で「このコンピュータを信頼」を選択しておくこと。Automatic 署名は端末が Developer Portal に登録されている必要があり、未登録なら Xcode が接続時に登録する。**この手順はエージェントでは完了できない。**

**検証済みの前提**（XcodeGen 2.44.1 で実測）: `CODE_SIGN_STYLE` を `configs:` 配下に書くと `ProvisioningStyle` が `project.pbxproj` の TargetAttributes に出力されない。プロジェクトレベルの `settings.base` に書いた場合のみ出力される。

- [ ] **Step 1: 現状を記録する**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
grep -c "ProvisioningStyle = Manual" Kanverta.xcodeproj/project.pbxproj
```

期待: `4`

- [ ] **Step 2: プロジェクト全体を Automatic 署名にする**

`project.yml` の `settings.base`（25-31行目）を置き換え:

```yaml
settings:
  base:
    SWIFT_VERSION: "5.9"
    DEVELOPMENT_TEAM: "N9DQ8RB7VC"
    CODE_SIGN_STYLE: Automatic
    MARKETING_VERSION: "1.0.0"
    CURRENT_PROJECT_VERSION: "23"
    INFOPLIST_KEY_CFBundleDevelopmentRegion: en
```

`CODE_SIGN_IDENTITY: "Apple Distribution"` の行は削除する。Automatic 署名では Xcode が Debug に Development、Release に Distribution を自動選択するため、identity を固定すると実機デバッグができない。

- [ ] **Step 3: 生成結果を検証する**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && xcodegen generate && \
echo "Automatic の数: $(grep -c 'ProvisioningStyle = Automatic' Kanverta.xcodeproj/project.pbxproj)" && \
grep -n 'CODE_SIGN_IDENTITY = "Apple Distribution"' Kanverta.xcodeproj/project.pbxproj || echo "Apple Distribution の固定なし"
```

期待: `Automatic の数: 4`、かつ `Apple Distribution の固定なし`

4件でない場合は案が機能していない。**その場合は先に進まず報告すること。** 代替案は `settings.base` を `CODE_SIGN_STYLE: Manual` のまま維持し、Debug 構成に `CODE_SIGN_IDENTITY[sdk=iphoneos*]: "Apple Development"` と開発用プロビジョニングプロファイルを指定する方式だが、プロファイルの用意が別途必要になる。

- [ ] **Step 4: シミュレータビルドが壊れていないことを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' 2>&1 | tail -25
```

期待: 失敗が39件のままで、OCR系3スイート以外に失敗が増えていないこと。`** TEST FAILED **` の表示自体は想定内。

- [ ] **Step 5: 実機ビルド（要 iPhone 接続）**

iPhone を接続した状態で:

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild -project Kanverta.xcodeproj -scheme Kanverta \
  -destination 'platform=iOS,id=00008110-000604EC36BA401E' build 2>&1 | tail -25
```

期待: `BUILD SUCCEEDED`

署名エラーが出た場合は Xcode を GUI で開き、Signing & Capabilities タブで警告内容を確認する。端末未登録が原因なら Xcode が登録を促す。

- [ ] **Step 6: コミット**

```bash
git add project.yml Kanverta.xcodeproj
git commit -m "build: 実機デバッグ用に Automatic 署名へ変更"
```

---

## 動作確認シナリオ（実機）

実装完了後、実機で以下を確認する。

1. **通貨ペアの復元** — ペアを `EUR → GBP` に変更 → アプリを完全終了 → 再起動 → `EUR → GBP` のままであること
2. **タブ往復** — トラベルタブに移動して換算タブに戻る → ペアが維持されていること
3. **金額はリセット** — 金額を入力してアプリを再起動 → 金額欄が空であること
4. **設定画面** — 通貨ピッカーが消えていること
5. **スワップ** — スワップ後にアプリを再起動 → スワップ後のペアで復帰すること
6. **GPS 提案** — 位置情報を許可し、現在地の通貨が `to` と異なる状態で起動 → 提案バナーが1度だけ出ること。閉じて再起動しても再表示されないこと
7. **ヘルプ** — 設定 > ヘルプ > GPS の説明文が新しい挙動になっていること
