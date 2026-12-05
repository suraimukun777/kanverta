# 両替チェック Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 下のタブに「両替チェック」を足し、両替所の看板のレートを入れると判定（良い／普通／高い）・受け取れる額・損する金額が出るようにする。タブバーで低くなった iPhone SE の換算画面も崩れないように調整する。

**Architecture:** 判定と計算は画面から切り離した純粋な計算部品 `ExchangeCheck`（enum の static 関数）にまとめる。`ExchangeCheckViewModel` が入力の文字列・通貨の役割・市場レートを持ち、`ExchangeCheck` を呼ぶ。`ConvertViewModel` は `MainTabView` が作って、2つのタブで共有する。SE は `ConvertLayout` の `.tight` 段階で金額の文字を小さくし、テンキーのキーの下限を 56→49pt に下げて収める。

**Tech Stack:** SwiftUI, Observation (`@Observable`), XCTest / XCUITest, XcodeGen

**Spec:** `docs/superpowers/specs/2026-12-05-exchange-check-design.md`

## Global Constraints

- 日本語で応答。ビルドは `DEVELOPER_DIR=/Applications/Xcode-26.3.app/Contents/Developer`（xcode-select は変えない）。ファイルを足したら `xcodegen generate`。
- 判定：上乗せ率 < 3 → 良い、3 ≤ x < 7 → 普通、≥ 7 → 高い。全通貨共通。
- 看板の数字の解釈候補：`x`, `1/x`, `x/100`, `100/x`, `x/1000`, `1000/x`。市場レート `m` の `[m/1.3, m×1.3]` に入るものだけ採用し、`|log(c/m)|` の小さい順に並べる。
- 上乗せ率 < −0.5% は判定せず「もう一方の数字を」案内。受け取り額 ≤ 0 は「手数料が金額を上回る」。
- 手数料なし・% は金額が空でも判定を出す（受け取り額などは出さない）。固定額は金額が入るまで判定を出さない。
- 暗号通貨・貴金属（`CurrencyService.specialCodes`）を含むペアは判定しない。
- UI 文字列は `String(localized:)`、8言語（en, ja, zh-Hans, ko, es, fr, de, pt-BR）すべてに追加。
- テンキーのキーは 49pt 未満にしない（演算子キー ≥ 40pt）。SE で換算画面の要素を隠さない。
- 作業ブランチ `feature/exchange-check`。1.0.1 は審査中なので main には動作確認後にマージ。push はユーザーの確認後。

## Review Focus

1. EU ロケール（小数点が「,」）で看板のレート「0,2185」を打っても正しく読める。→ Task 2 のテスト `testParsesCommaDecimal`。
2. 市場レートの取得前・オフラインでキャッシュなしのとき、判定を出さず理由を出す（クラッシュしない）。→ Task 2 `testNoMarketRateGivesNoVerdict`。
3. 換算タブで通貨を変えたあと両替チェックに切り替えると、新しいペアの市場レートで判定される（古いレートを使わない）。→ Task 2 `testPairChangeRefetchesMidRate`。
4. ウィジェットのタップ（`kanverta://convert?...`）で両替チェックタブにいても換算タブに切り替わってペアが入る。→ Task 3 の UI 動作確認手順。
5. 金額や看板に巨大な数・0・空・「.」だけを入れても NaN/∞ を表示しない。→ Task 1 `testRejectsNonPositiveAndNonFinite`、Task 2 `testParsesGarbageAsNil`。

---

### Task 1: 計算部品 `ExchangeCheck`

**Files:**
- Create: `Kanverta/Services/ExchangeCheck/ExchangeCheck.swift`
- Test: `KanvertaTests/Services/ExchangeCheckTests.swift`

**Interfaces:**
- Produces:
```swift
enum ExchangeCheck {
    enum Reading: CaseIterable, Equatable { case direct, inverse, per100, inversePer100, per1000, inversePer1000 }
    struct Interpretation: Equatable { let reading: Reading; let rate: Double }   // rate = 1 give あたりの receive
    enum Fee: Equatable { case none, percent(Double), fixedInReceive(Double), fixedInGive(Double) }
    enum Verdict: Equatable { case good, fair, expensive }
    struct Result: Equatable {
        let verdict: Verdict
        let markupPercent: Double
        let received: Double?        // a が無ければ nil
        let marketReceived: Double?
        let lossInReceive: Double?
        let lossInGive: Double?
    }
    enum Outcome: Equatable { case result(Result), rateMismatch, tooGood, feeExceedsAmount, needsAmount }

    static func interpretations(boardNumber x: Double, midRate m: Double) -> [Interpretation]
    static func verdict(markupPercent: Double) -> Verdict
    static func evaluate(boardRate b: Double, midRate m: Double, amount a: Double?, fee: Fee) -> Outcome
}
```

- [ ] **Step 1: Write the failing tests**

```swift
final class ExchangeCheckTests: XCTestCase {
    func testDirectReadingWins() {   // 1 USD = 32.10 THB, m = 32.5
        XCTAssertEqual(ExchangeCheck.interpretations(boardNumber: 32.10, midRate: 32.5).first?.reading, .direct)
    }
    func testInverseReading() {      // JPY→THB m=0.2225, 看板「4.60」(1 THB = 4.60 JPY)
        let i = ExchangeCheck.interpretations(boardNumber: 4.60, midRate: 0.2225).first
        XCTAssertEqual(i?.reading, .inverse); XCTAssertEqual(i!.rate, 1/4.60, accuracy: 1e-9)
    }
    func testPer100Reading() {       // JPY→KRW m=9.3, 看板「100円 = 905」
        XCTAssertEqual(ExchangeCheck.interpretations(boardNumber: 905, midRate: 9.3).first?.reading, .per100)
    }
    func testPer1000Reading() {      // JPY→VND m=165, 看板「1000円 = 160,000」
        XCTAssertEqual(ExchangeCheck.interpretations(boardNumber: 160_000, midRate: 165).first?.reading, .per1000)
    }
    func testNoReadingFarFromMarket() {
        XCTAssertTrue(ExchangeCheck.interpretations(boardNumber: 50, midRate: 32.5).isEmpty)
    }
    func testAmbiguousNearOneListsBothSortedByCloseness() {  // USD→EUR m=0.92, 看板 0.90
        let r = ExchangeCheck.interpretations(boardNumber: 0.90, midRate: 0.92).map(\.reading)
        XCTAssertEqual(Array(r.prefix(2)), [.direct, .inverse])
    }
    func testVerdictBoundaries() {
        XCTAssertEqual(ExchangeCheck.verdict(markupPercent: 2.99), .good)
        XCTAssertEqual(ExchangeCheck.verdict(markupPercent: 3.00), .fair)
        XCTAssertEqual(ExchangeCheck.verdict(markupPercent: 6.99), .fair)
        XCTAssertEqual(ExchangeCheck.verdict(markupPercent: 7.00), .expensive)
    }
    func testNoFeeWithAmount() {     // a=300, b=31.5, m=32.5 → r=9450, fair=9750, markup≈3.077
        guard case .result(let r) = ExchangeCheck.evaluate(boardRate: 31.5, midRate: 32.5, amount: 300, fee: .none) else { return XCTFail() }
        XCTAssertEqual(r.received!, 9450, accuracy: 1e-6); XCTAssertEqual(r.lossInReceive!, 300, accuracy: 1e-6)
        XCTAssertEqual(r.lossInGive!, 300/32.5, accuracy: 1e-6); XCTAssertEqual(r.verdict, .fair)
    }
    func testPercentFeeWithoutAmountStillJudges() {  // b=32.5 で手数料 2% → markup 2
        guard case .result(let r) = ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: nil, fee: .percent(2)) else { return XCTFail() }
        XCTAssertEqual(r.markupPercent, 2, accuracy: 1e-9); XCTAssertNil(r.received); XCTAssertEqual(r.verdict, .good)
    }
    func testFixedFeeNeedsAmount() {
        XCTAssertEqual(ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: nil, fee: .fixedInReceive(100)), .needsAmount)
    }
    func testFixedFeeInReceive() {   // r = 100*32.5 - 100 = 3150, fair 3250 → 3.077%
        guard case .result(let r) = ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: 100, fee: .fixedInReceive(100)) else { return XCTFail() }
        XCTAssertEqual(r.received!, 3150, accuracy: 1e-6)
    }
    func testFixedFeeInGive() {      // r = (100-2)*32.5 = 3185
        guard case .result(let r) = ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: 100, fee: .fixedInGive(2)) else { return XCTFail() }
        XCTAssertEqual(r.received!, 3185, accuracy: 1e-6)
    }
    func testFeeExceedingAmount() {
        XCTAssertEqual(ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: 1, fee: .fixedInReceive(50)), .feeExceedsAmount)
    }
    func testTooGoodMeansOtherSideOfBoard() {   // b が m より 1% 良い
        XCTAssertEqual(ExchangeCheck.evaluate(boardRate: 32.825, midRate: 32.5, amount: nil, fee: .none), .tooGood)
    }
    func testSlightlyBetterThanMarketIsStillGood() {  // -0.3% は許容
        guard case .result(let r) = ExchangeCheck.evaluate(boardRate: 32.5975, midRate: 32.5, amount: nil, fee: .none) else { return XCTFail() }
        XCTAssertEqual(r.verdict, .good)
    }
    func testRejectsNonPositiveAndNonFinite() {
        XCTAssertTrue(ExchangeCheck.interpretations(boardNumber: 0, midRate: 32.5).isEmpty)
        XCTAssertTrue(ExchangeCheck.interpretations(boardNumber: .infinity, midRate: 32.5).isEmpty)
        XCTAssertEqual(ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: 0, fee: .none),
                       ExchangeCheck.evaluate(boardRate: 32.5, midRate: 32.5, amount: nil, fee: .none),
                       "金額 0 は未入力と同じ扱い")
    }
}
```

- [ ] **Step 2: Run to verify it fails**
Run: `xcodegen generate && DEVELOPER_DIR=/Applications/Xcode-26.3.app/Contents/Developer xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta -destination 'platform=iOS Simulator,id=6FCCCC76-A96E-4D63-9AA5-E402D90A0C30' -only-testing:KanvertaTests/ExchangeCheckTests`
Expected: ビルドエラー（`ExchangeCheck` が無い）

- [ ] **Step 3: Implement `ExchangeCheck` in `Kanverta/Services/ExchangeCheck/ExchangeCheck.swift`**
`interpretations`: x・m が有限かつ正でなければ空。各 Reading の rate を出し、`m/1.3...m*1.3` に入るものを `abs(log(rate/m))` 昇順。`evaluate`: 金額 `a` は `nil`・0 以下・非有限を「なし」とする。上乗せ率は、手数料なし → `(m−b)/m×100`、% → `(m − b×(1−p/100))/m×100`、固定 → `a` 必須で `(fair−r)/fair×100`。`markup < −0.5` → `.tooGood`、`r ≤ 0` → `.feeExceedsAmount`。

- [ ] **Step 4: Run tests → PASS**（Step 2 と同じコマンド）

- [ ] **Step 5: Commit** `git commit -m "feat: 両替チェックの計算部品（解釈・上乗せ率・判定）"`

---

### Task 2: `ExchangeCheckViewModel`

**Files:**
- Create: `Kanverta/ViewModels/ExchangeCheckViewModel.swift`
- Test: `KanvertaTests/ViewModels/ExchangeCheckViewModelTests.swift`（`MockCurrencyService` を使う）

**Interfaces:**
- Consumes: Task 1 の `ExchangeCheck`。`ConvertViewModel.fromCurrency / toCurrency / gpsDetectedCurrency`、`CurrencyServiceProtocol.convert(amount:from:to:)`（`.rate` を市場レートとして使う）、`.lastUpdated`。
- Produces:
```swift
@MainActor @Observable final class ExchangeCheckViewModel {
    enum FeeUnit: CaseIterable { case percent, fixedReceive, fixedGive }
    enum State: Equatable {
        case empty                      // 看板の数字が未入力
        case specialCurrency            // 暗号通貨・貴金属を含む
        case noMarketRate
        case rateMismatch
        case outcome(ExchangeCheck.Outcome, ExchangeCheck.Interpretation)
    }
    init(pair: ConvertViewModel, service: CurrencyServiceProtocol)
    var boardText: String; var amountText: String; var feeText: String; var feeUnit: FeeUnit
    var giveCurrency: String { get }; var receiveCurrency: String { get }
    private(set) var midRate: Double?; private(set) var lastUpdated: Date?
    var state: State { get }
    var interpretationCount: Int { get }
    func swapRoles()
    func cycleInterpretation()
    func refreshMidRate() async
    func setGiveCurrency(_ code: String); func setReceiveCurrency(_ code: String)   // 共有ペアに書き戻す
    static func parseNumber(_ text: String) -> Double?
}
```
役割：`gpsDetectedCurrency` がペアに含まれればそれが受け取る側、なければ `fromCurrency`。`swapRoles()` はこの VM 内の反転フラグだけを変える（`ConvertViewModel` のペアは変えない）。`setGive/ReceiveCurrency` は、その役割に当たる `fromCurrency`/`toCurrency` を `pair.batchUpdate` で書き換える。通貨・入力が変わったら解釈の選択位置を 0 に戻す。

- [ ] **Step 1: Write the failing tests**（名前と要点）
  - `testReceiveIsGPSCurrencyWhenInPair`：from=JPY,to=THB,gps=THB → receive THB, give JPY
  - `testReceiveDefaultsToFromCurrency`：from=THB,to=JPY,gps=nil → receive THB
  - `testSwapRolesDoesNotChangeConvertPair`：swap 後 receive=JPY、`pair.fromCurrency` は THB のまま
  - `testParsesCommaDecimal`：`parseNumber("0,2185") == 0.2185`、`parseNumber("0.2185") == 0.2185`、`parseNumber("1,234.5") == 1234.5`、`parseNumber("1.234,5") == 1234.5`
  - `testParsesGarbageAsNil`：`""`, `"."`, `","`, `"abc"`, `"1e999"` → nil
  - `testNoMarketRateGivesNoVerdict`：convert が throw → `state == .noMarketRate`（board 入力済み）
  - `testSpecialCurrencyGivesNoVerdict`：from=BTC → `.specialCurrency`
  - `testPairChangeRefetchesMidRate`：rate 32.5 で refresh 後、pair を JPY/KRW に変えて refresh → midRate が新ペアの値
  - `testCycleInterpretationMovesToNextReading`：m=0.92、board「0.90」→ 初期 `.direct`、cycle 後 `.inverse`、もう一度で `.direct`
  - `testFeeUnitMapsToFee`：feeText「2」, `.fixedGive` → evaluate に `.fixedInGive(2)` が渡る（state の受け取り額で確認）
- [ ] **Step 2: Run → FAIL**（`-only-testing:KanvertaTests/ExchangeCheckViewModelTests`）
- [ ] **Step 3: Implement.** `parseNumber`：空白除去→「,」と「.」が両方あれば後ろに現れた方を小数点・他方を区切りとして除去、片方だけならそれを小数点とみなす（`.decimalPad` は端末ロケールの小数点しか出さないため）。結果が有限かつ正のときだけ返す。
- [ ] **Step 4: Run → PASS**
- [ ] **Step 5: Commit** `feat: 両替チェックの ViewModel（通貨の役割・入力・市場レート）`

---

### Task 3: タブの復活と両替チェック画面

**Files:**
- Create: `Kanverta/App/MainTabView.swift`, `Kanverta/Views/ExchangeCheck/ExchangeCheckScreen.swift`
- Modify: `Kanverta/App/ContentView.swift`（`mainContent` を `MainTabView` に）、`Kanverta/Views/Convert/ConvertScreen.swift`（VM と LocationService を外から受け取る。生成と `onOpenURL` は `MainTabView` へ）、`Kanverta/Views/Shared/HelpView.swift`（節を1つ追加）、8言語の `Localizable.strings`
- Test: `KanvertaUITests/KanvertaUITests.swift`（`ExchangeCheckUITests`）

**Interfaces:**
- Consumes: Task 2 の `ExchangeCheckViewModel`。
- Produces: `MainTabView` が `ConvertViewModel` を1つだけ作り、`ConvertScreen(viewModel:locationService:)` と `ExchangeCheckScreen(viewModel:)` に渡す。タブの accessibilityIdentifier は `tab.convert` / `tab.exchangeCheck`。画面の主要要素の identifier：`exchange.boardField`, `exchange.amountField`, `exchange.feeField`, `exchange.verdict`, `exchange.received`, `exchange.loss`, `exchange.interpretation`, `exchange.swap`, `exchange.marketRate`。

- [ ] **Step 1: Write the failing UI test** `ExchangeCheckUITests.testShowsVerdictAfterEnteringBoardRate`：`tab.exchangeCheck` をタップ → 市場レートの行 `exchange.marketRate`（`accessibilityValue` に生の市場レートを小数点「.」で入れる）が出るのを待ち、その値を `exchange.boardField` に入力 → `exchange.verdict` が 5 秒以内に存在し「良い」系のラベル。もう1本 `testTabsSwitchBack`：両替チェック→換算で `numpad.1` が見える。
- [ ] **Step 2: Run → FAIL**（`-only-testing:KanvertaUITests/ExchangeCheckUITests`）
- [ ] **Step 3: Implement.**
  - `MainTabView`：`VStack(spacing:0) { TabView(selection:) {...}.tint(Color.kanvertaAccent); BannerAdView (isAdFree でなければ) }`。`onOpenURL` でウィジェットのペアを適用し、選択タブを換算に戻す（今の `applyWidgetPair` の「VM ができる前に届いた分を保持」も移す）。
  - `ExchangeCheckScreen`：spec の「画面」の並び。判定は文字＋SF Symbol＋色（良い `checkmark.circle.fill` 緑／普通 `minus.circle.fill` 黄／高い `exclamationmark.triangle.fill` 赤）。看板欄の下に常に「数字が2つあるときは、受け取りが少なくなる方」。キーボードは `.decimalPad`、スクロール可、`scrollDismissesKeyboard(.interactively)`。通貨ボタンで `CurrencyPickerSheet` を開き `setGive/ReceiveCurrency`。`.task(id: give+receive)` で `refreshMidRate()`。各 State の文言を出す。市場レートの時刻を出す。
  - 文言キー（8言語）：`tab.convert`, `tab.exchangeCheck`, `exchange.*`（見出し・各欄・ヒント・判定3つ・受け取り・市場レートなら・損・各エラー状態・解釈の行「%@ として計算」・手数料の単位3つ）、`help.exchangeCheck.title/body`。
- [ ] **Step 4: Run → PASS**、加えて `KanvertaUITests` 全体と `KanvertaTests` 全体を回して緑を確認。手でウィジェットの URL を試す：`xcrun simctl openurl <id> "kanverta://convert?from=EUR&to=JPY"` を両替チェックタブ表示中に実行 → 換算タブに切り替わり EUR→JPY。
- [ ] **Step 5: Commit** `feat: 下のタブを戻して両替チェック画面を追加`

---

### Task 4: iPhone SE の換算画面を収める

**Files:**
- Modify: `Kanverta/Utilities/Constants.swift`（`numberPadMinButtonHeight: CGFloat = 49` を追加）、`Kanverta/Views/Shared/NumberPadView.swift`（`fittedButtonHeight` の下限を base 56 → `numberPadMinButtonHeight`）、`Kanverta/Utilities/ConvertLayout.swift`（`func amountFontSize(for density: CardStackDensity) -> CGFloat`：`.tight` は `44 * scale`、他は `56 * scale`。必要なら密度の境目を実測値で更新）、`ConvertScreen.swift` の金額フォント2か所（380, 433 付近）
- Test: `KanvertaTests/Views/NumberPadViewTests.swift`, `KanvertaTests/Views/ConvertLayoutTests.swift`

- [ ] **Step 1: 実測。** Task 3 の状態で、SE（96D06DDF…）・iPhone 16（6FCCCC76…）・Pro Max（69CD84C7…）それぞれ広告あり（`-debugShowAds`）／なしで、換算画面の `GeometryReader` の高さを一時ログか一時 UI テストで測り、ledger に記録。スクリーンショットも撮る（変更前の記録）。
- [ ] **Step 2: Write the failing tests**
  - `testSEWithTabBarShrinksKeysButNotBelowFloor`：`fitted(504, 実測した SE の内容の高さ)` が 49 以上 56 未満
  - `testKeyFloorKeepsOperatorKeysAtLeast40`：`NumberPadView.operatorKeyHeight(buttonHeight: AppConstants.Layout.numberPadMinButtonHeight) >= 40`
  - `testTightDensityUsesSmallerAmountFont`：`ConvertLayout(isRegularWidth:false).amountFontSize(for: .tight) == 44`、`.compact` と `.regular` は 56
  - `testSETabBarHeightIsTight`：実測した SE の高さ（広告あり・なし）が `.tight`、iPhone 16 の高さが `.compact`
  - 既存 `testShortScreenKeepsBaseHeight` は「SE（タブバーなし 553pt）」前提なので、新しい前提に合わせて書き換える（ledger に Ruling）
- [ ] **Step 3: Run → FAIL** (`-only-testing:KanvertaTests/NumberPadFittedHeightTests -only-testing:KanvertaTests/ConvertLayoutTests -only-testing:KanvertaTests/NumberPadViewTests`)
- [ ] **Step 4: Implement.** それでも SE（広告あり）でレート行がテンキーに重なる場合は、`.tight` だけカード内の上下余白を詰める（44pt 以上の要素は保つ）。
- [ ] **Step 5: Run → PASS**、全ユニットテスト緑。
- [ ] **Step 6: 目で確認。** 3機種×広告あり/なしで換算画面と両替チェック画面のスクリーンショットを撮り、1枚に並べて確認：レート行・お気に入り通貨の行・カード・テンキー全部が見え、カードが重ならず、⇆ がカードにまたがっている。両替チェックで判定が出た状態も撮る。
- [ ] **Step 7: Commit** `fix: タブバーで低くなった iPhone SE でも換算画面を収める`

---

### Task 5: 仕上げ

- [ ] `CLAUDE.md` の「タブなし、換算画面1つ」とディレクトリ構造・テスト件数を実態に合わせる。
- [ ] 全テスト（ユニット＋UI）を回して緑を確認。
- [ ] Commit `docs: 両替チェックタブを CLAUDE.md に反映`
