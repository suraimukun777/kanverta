# 旅行タブの削除 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 旅行タブと4つの旅行ツールを消し、タブバーのない換算だけのアプリにする。説明文・ドキュメントを実際の機能に合わせる。

**Architecture:** `ContentView` の `TabView` をやめて `ConvertScreen` を直接置く。旅行専用の画面・サービス・データ・文言・テストを削除する。旅行画面のためにあった `NumberPadView.showsOperators` は呼び出し元が換算画面だけになるので外す。

**Tech Stack:** Swift / SwiftUI / XCTest / XCUITest / XcodeGen

**Spec:** `docs/superpowers/specs/2026-11-30-remove-travel-tab-design.md`

## Global Constraints

- `DEVELOPER_DIR=/Applications/Xcode-26.3.app/Contents/Developer`、シミュレータ `6FCCCC76-A96E-4D63-9AA5-E402D90A0C30`（iOS 18.6）
- ファイルを消したら `xcodegen generate` を実行する
- 文言の削除は8言語（en, ja, zh-Hans, ko, es, fr, de, pt-BR）すべてで行う
- 位置情報（`LocationService`、`NSLocationWhenInUseUsageDescription`）は残す
- 広告バナー（`BannerAdView`）は今と同じく画面の下に残す

## Review Focus

1. **タブバーがなくなった後の換算画面の下端**: 広告バナーとテンキーが重ならない、広告除去済みでも余白が崩れない
2. **`SharedConversionState` を消した後の換算画面**: 通貨・金額の変更が他に影響しない（`onChange` の同期を消すだけ）
3. **消した文言キーを参照する残りのコード**: `String(localized:)` のキーが1つも残っていない（残るとキー名がそのまま表示される）
4. **ヘルプ画面**: 旅行の節を消した後、他の節の順番と表示が崩れない
5. **UI テスト**: タブの存在を前提にしたテストが残っていない

---

### Task 1: 旅行タブと旅行ツールの削除

**Files:**
- Modify: `Kanverta/App/ContentView.swift`（`TabView`・`AppTab`・`SharedConversionState`・`configureTabBarAppearance` を削除）
- Modify: `Kanverta/Views/Convert/ConvertScreen.swift`（`sharedConversion` 引数と `onChange` の同期を削除）
- Modify: `Kanverta/Views/Shared/HelpView.swift:20`（旅行の節を削除）
- Delete: `Kanverta/Views/Travel/`（5ファイル）、`Kanverta/Services/TipCalculatorService.swift`、`TaxCalculatorService.swift`、`BillSplitService.swift`、`Kanverta/Resources/TaxRateData.json`、`TipCultureData.json`、`KanvertaTests/Services/CalculatorServiceTests.swift`
- Modify: 8言語の `Localizable.strings`（`tab.*`、`nav.travelTools` / `nav.tipCalculator` / `nav.billSplit` / `nav.taxCalculator`、`travel.*`、`tip.*`、`tax.*`、`bill.*`、`slider.tipPercent` / `slider.rate` など旅行画面だけが使うキー、`help.travel.*`、チップ文化メモ）。削除前に各キーがコード中で他に使われていないことを grep で確認する
- Modify: `KanvertaUITests/KanvertaUITests.swift`（`testSwitchToTravelTab`、`testTravelToolsNavigation` を削除）

- [ ] **Step 1: 失敗する UI テストを書く**（NavigationUITests）

```swift
func testAppHasNoTabBar() {
    XCTAssertTrue(app.buttons["numpad.1"].waitForExistence(timeout: 5))
    XCTAssertEqual(app.tabBars.count, 0, "換算だけのアプリなのでタブバーは出さない")
}
```

- [ ] **Step 2: 実行して失敗を確認する**（タブバーが1つある）
- [ ] **Step 3: 削除する**（上の Files のとおり。`xcodegen generate`）
- [ ] **Step 4: ユニットテスト全件と `testAppHasNoTabBar` が通ることを確認する。残った文言キーの参照を grep で確認する**
- [ ] **Step 5: コミット** `feat: 旅行タブを削除して換算だけのアプリにする`

---

### Task 2: テンキーの `showsOperators` を外す

**Files:**
- Modify: `Kanverta/Views/Shared/NumberPadView.swift`（`showsOperators` と、演算子列がない場合の分岐を削除。`keyLayout()` は引数なし）
- Modify: `Kanverta/Views/Convert/ConvertScreen.swift:661`
- Test: `KanvertaTests/Views/NumberPadViewTests.swift`

**Interfaces:**
- Produces: `static func keyLayout() -> KeypadLayout`

- [ ] **Step 1: テストを書き換える**: 旅行画面を守るための2つ（`testDefaultKeypadHasOriginalTwelveKeysAndNoOperators`、`testShowsOperatorsDefaultsToFalse`）と `testDigitRowsAreUnchangedWhenOperatorsAreShown` を消し、次に置き換える

```swift
func testKeypadHasTwelveDigitKeys() {
    XCTAssertEqual(NumberPadView.keyLayout().digitRows.flatMap { $0 }.count, 12)
}
func testOperatorColumnIsDivideMultiplySubtractAddEquals() {
    XCTAssertEqual(NumberPadView.keyLayout().operatorColumn,
                   [.op(.divide), .op(.multiply), .op(.subtract), .op(.add), .equals])
}
```

- [ ] **Step 2: 実行して失敗を確認する**（`keyLayout()` が未定義でコンパイルエラー）
- [ ] **Step 3: 実装する**
- [ ] **Step 4: ユニットテスト全件と FormulaInputUITests が通ることを確認する**
- [ ] **Step 5: コミット** `refactor: 旅行画面用のテンキー切り替えを削除`

---

### Task 3: ドキュメントと説明文

**Files:**
- Modify: `CLAUDE.md`（旅行ツール、Apple Watch、Live Activity、レートアラートの記述を実態に合わせる）
- Modify: `docs/RELEASE.md`（App Store 説明文とキーワードの ja / en を実際の機能だけに書き直す）

- [ ] **Step 1: 書き直す**。説明文に書けるのは、コードで確認できた機能だけ: 通貨換算（法定通貨・暗号通貨・貴金属）、カメラで値札を読む、「=」付きの計算、GPS で現地通貨を検出、チャート（1W〜5Y）、お気に入り、履歴とエクスポート、ウィジェット（ホーム・ロック画面）、オフライン、8言語、ダークモード、広告除去
- [ ] **Step 2: コミット** `docs: 旅行ツールの削除と実際の機能に合わせて説明文を更新`

App Store Connect への説明文の反映と審査提出は、ユーザーに文面を見せてから行う（このプランの外）。
