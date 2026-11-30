# 「=」キー追加とチャートボタン移動 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 数式は「=」を押したときだけ評価・換算されるようにし、テンキー右端の列を ÷ × − + = の5キーにする。あわせてチャートボタンを上のバーの ⭐ の右へ移す。

**Architecture:** `ConvertViewModel` は演算子を含む入力を評価しなくなり、「式を入力中」の状態として扱う（換算結果は「―」）。新しい `commitFormula()` が式を評価し、答えを変換元通貨の小数桁で丸めて `inputAmount` に書き戻す。書き戻しは通常の数値入力と同じ `didSet` → デバウンス → `convert()` の経路をたどる。`NumberPadView` は「=」キーを `onCommit` コールバックで呼び出し元に渡す。

**Tech Stack:** SwiftUI / XCTest / XcodeGen

**Spec:** `docs/superpowers/specs/2026-11-30-equals-key-and-chart-button-design.md`

## Global Constraints

- 作業ブランチ: `feature/equals-key-and-chart-button`（作成済み。設計メモは `4117e6f` でコミット済み）
- **Xcode は 26.3 を使う。** すべての xcodebuild の前に `export DEVELOPER_DIR=/Applications/Xcode-26.3.app/Contents/Developer` を付ける。`xcode-select` は変更しない（別プロジェクトが 16.4 を使っている）
- **テストは iOS 18.6 のシミュレータ「Kanverta Test iPhone 16」で実行する。** この Mac は RAM 8GB で、iOS 26 のシミュレータはメモリ不足で落ちる。
  ユニットテストのコマンド:
  `cd /Users/kugeraihikaru/アプリ/app2/Kanverta && export DEVELOPER_DIR=/Applications/Xcode-26.3.app/Contents/Developer && xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator -destination 'platform=iOS Simulator,id=6FCCCC76-A96E-4D63-9AA5-E402D90A0C30' -only-testing:KanvertaTests 2>&1 | grep -E "error:|Executed|TEST" | tail -5`
- テスト結果の報告には、実際の `Executed N tests, with M failures` と `TEST SUCCEEDED/FAILED` を含めること。「ビルド成功」や「exit code 0」だけでは結果として認めない
- シミュレータが固まった場合（`Early unexpected exit`、ハング、`launchd_sim` のエラー）は、`killall -9 com.apple.CoreSimulatorService` して5秒待ち、1回だけ再試行する。それでもだめなら止めて報告する（Mac の再起動が必要になることがある）
- 新しい UI 文字列は 8言語すべて（en, ja, zh-Hans, ko, es, fr, de, pt-BR）の `Kanverta/Resources/<lang>.lproj/Localizable.strings` に追加する
- マジックナンバーは `AppConstants`（`Kanverta/Utilities/Constants.swift`）に置く
- 新しいファイルは作らない（`xcodegen generate` は不要）。もし作った場合は `xcodegen generate` を実行し、`Kanverta.xcodeproj` もコミットに含める
- 演算子キーを出さない画面（トラベル4画面: `BillSplitView`, `TipCalculatorView`, `FeeCalculatorView`, `TaxCalculatorView`）のテンキーは 3×4 のまま変えない
- テンキー全体の高さを増やさない（大きい文字サイズでのはみ出しの修正 `d59bb32` を壊さないため）

## Review Focus

1. **答えが負になる式（`5-10=`）**: `isValidExpression` は先頭の `-` を受け付けないので、書き戻しは `didSet` で無言で弾かれる。期待する動き: 式がそのまま残り、クラッシュしない → Task 1 の `testCommitWithNegativeResultLeavesTheExpression` で固定する
2. **答えが平文の上限（`AppConstants.Limits.maxInputLength = 15` 文字）を超える式（`999999999*999999999=`）**: 書き戻しが弾かれる。期待する動き: 式がそのまま残る → Task 1 の `testCommitWithOversizedResultLeavesTheExpression` で固定する
3. **評価を待っている間に次のキーを打った場合**: 古い評価結果で新しい入力を上書きしてはいけない → Task 1 の `testCommitDoesNotOverwriteInputTypedDuringEvaluation` で固定する
4. **式を入力中に通貨を入れ替えた場合**: 式は残り、換算結果は「―」のまま、レートは新しいペアの値になる → Task 1 の `testSwapWhileFormulaPendingKeepsTheExpression` で固定する
5. **「=」で確定したあとの履歴の自動保存**: 確定後は平文の数値として換算されるので、履歴には答えの値が1件だけ残る（入力中には残らない） → Task 1 の `testCommittedFormulaIsSavedToHistoryAsItsValue` で固定する

---

### Task 1: ViewModel を「=」で確定する方式に変える

**Files:**
- Modify: `Kanverta/ViewModels/ConvertViewModel.swift`（`formulaSubtotal` :39-41、`formattedResult` / `formattedInput` / `formulaExpression` :148-169、`resolveAmount` :390-421、`swapCurrencies` :423-472、`saveToHistory` :474-481）
- Test: `KanvertaTests/ViewModels/ConvertViewModelTests.swift`（`// MARK: - 数式入力` :1000-1155）

**Interfaces:**
- Produces:
  - `var isFormulaPending: Bool { get }`: `inputAmount` に演算子が含まれていれば true
  - `func commitFormula() async`: 「=」が押されたときに呼ぶ
  - `formattedResult`: `isFormulaPending` のときは `"―"`（U+2015）を返す
  - `formattedInput`: `isFormulaPending` のときは `FormulaInputRules.displayString(inputAmount)` を返す
- Removes: `formulaSubtotal` と `formulaExpression`（使い道がなくなるため。`ConversionHistory.formulaExpression` は別物なので残す）

- [ ] **Step 1: 既存の数式テストを新しい方式に書き換え、新しいテストを足す**

`// MARK: - 数式入力` の範囲を次のように直す。`makeFormulaViewModel()`（USD→JPY、レート 150）とその上のコメントはそのまま使う。

削除するテスト（`formulaSubtotal` / `formulaExpression` 前提のもの）:
`testPlainNumberHasNoFormulaExpression`, `testFormulaExpressionUsesDisplayOperators`, `testFormulaProducesSubtotal`, `testUnfinishedFormulaProducesNoSubtotalAndNoError`, `testSubtotalFeedsTheConversion`, `testHistoryRecordsTheEvaluatedValueNotTheExpression`, `testSwapWithFormulaUsesTheSubtotalAndClearsIt`, `testManualSaveToHistoryWithFormulaSavesTheSubtotal`, `testFormattedInputShowsTheSubtotalForFormulas`

残すテスト: `testFormulaWithTwoDecimalsIsAccepted`

書き換えるテスト（ゼロ除算は「=」で起きるようにする）:
```swift
func testDivisionByZeroSetsErrorMessage() async {
    let sut = makeFormulaViewModel()
    sut.inputAmount = "120/0"
    await sut.commitFormula()
    XCTAssertEqual(sut.inputAmount, "120/0", "式は残る")
    XCTAssertNotNil(sut.errorMessage)
}

func testDivisionByZeroErrorMessageIsLocalized() async {
    let sut = makeFormulaViewModel()
    sut.inputAmount = "120/0"
    await sut.commitFormula()
    XCTAssertEqual(sut.errorMessage, AppError.divisionByZero.errorDescription)
}
```

`testCancelledConvertDoesNotWriteStateAfterResume` は、`convert()` が式を評価しなくなるので前提が崩れる。削除し、代わりに Review Focus 3 のテストで「await 中に入力が変わったら書き戻さない」を固定する。

追加するテスト:
```swift
func testFormulaIsNotEvaluatedUntilCommitted() async {
    let sut = makeFormulaViewModel()
    sut.inputAmount = "2+3"
    await sut.convert()
    XCTAssertTrue(sut.isFormulaPending)
    XCTAssertNil(sut.convertedAmount, "= を押すまで換算しない")
    XCTAssertEqual(sut.formattedResult, "―")
    XCTAssertEqual(sut.formattedInput, "2+3")
    XCTAssertNil(sut.errorMessage)
}

func testPendingFormulaShowsDisplayOperators() {
    let sut = makeFormulaViewModel()
    sut.inputAmount = "12*3"
    XCTAssertEqual(sut.formattedInput, "12×3")
}

func testPendingFormulaStillShowsTheRate() async {
    let sut = makeFormulaViewModel()
    sut.inputAmount = "2+3"
    await sut.convert()
    XCTAssertEqual(sut.rate ?? 0, 150, accuracy: 0.001, "レート行は消さない")
}

func testCommitReplacesTheExpressionWithItsValue() async {
    let sut = makeFormulaViewModel()
    sut.inputAmount = "120+35+48"
    await sut.commitFormula()
    XCTAssertEqual(sut.inputAmount, "203.00", "USD は小数2桁")
    XCTAssertFalse(sut.isFormulaPending)
}

func testCommitRoundsToZeroDecimalsForJPY() async {
    let sut = ConvertViewModel(
        service: MockCurrencyService(rates: ["USD": 0.0067]),
        stateStore: InMemoryConversionStateStore(
            lastCurrencyPair: CurrencyPair(from: "JPY", to: "USD")
        )
    )
    sut.inputAmount = "100/3"
    await sut.commitFormula()
    XCTAssertEqual(sut.inputAmount, "33")
}

func testCommittedValueIsConverted() async {
    let sut = makeFormulaViewModel()
    sut.inputAmount = "2+3"
    await sut.commitFormula()
    await sut.convert()
    XCTAssertEqual(sut.convertedAmount ?? 0, 750, accuracy: 0.001)
}

func testCommitOnPlainNumberDoesNothing() async {
    let sut = makeFormulaViewModel()
    sut.inputAmount = "120"
    await sut.commitFormula()
    XCTAssertEqual(sut.inputAmount, "120")
}

func testCommitOnUnfinishedFormulaDoesNothing() async {
    let sut = makeFormulaViewModel()
    sut.inputAmount = "120+"
    await sut.commitFormula()
    XCTAssertEqual(sut.inputAmount, "120+")
    XCTAssertNil(sut.errorMessage, "入力途中はエラーではない")
}

// Review Focus 1
func testCommitWithNegativeResultLeavesTheExpression() async {
    let sut = makeFormulaViewModel()
    sut.inputAmount = "5-10"
    await sut.commitFormula()
    XCTAssertEqual(sut.inputAmount, "5-10")
}

// Review Focus 2
func testCommitWithOversizedResultLeavesTheExpression() async {
    let sut = makeFormulaViewModel()
    sut.inputAmount = "999999999*999999999"
    await sut.commitFormula()
    XCTAssertEqual(sut.inputAmount, "999999999*999999999")
}

// Review Focus 3
func testCommitDoesNotOverwriteInputTypedDuringEvaluation() async {
    let sut = makeFormulaViewModel()
    sut.inputAmount = "2+3"
    let task = Task { await sut.commitFormula() }
    sut.inputAmount = "2+34"   // Task が走る前に MainActor 上で入力が進む
    await task.value
    XCTAssertEqual(sut.inputAmount, "2+34")
}

// Review Focus 4
func testSwapWhileFormulaPendingKeepsTheExpression() async {
    let sut = makeFormulaViewModel()
    sut.inputAmount = "2+3"
    await sut.convert()
    sut.swapCurrencies()
    await sut.convert()
    XCTAssertEqual(sut.inputAmount, "2+3")
    XCTAssertEqual(sut.fromCurrency, "JPY")
    XCTAssertNil(sut.convertedAmount)
    XCTAssertEqual(sut.formattedResult, "―")
}

// Review Focus 5
func testCommittedFormulaIsSavedToHistoryAsItsValue() async throws {
    let sut = makeFormulaViewModel()
    sut.modelContext = container.mainContext
    sut.inputAmount = "2+3"
    await sut.convert()
    XCTAssertEqual(try container.mainContext.fetch(FetchDescriptor<ConversionHistory>()).count, 0,
                   "入力中は履歴に残さない")
    await sut.commitFormula()
    await sut.convert()
    let entries = try container.mainContext.fetch(FetchDescriptor<ConversionHistory>())
    XCTAssertEqual(entries.count, 1)
    XCTAssertEqual(entries.first?.fromValue ?? 0, 5, accuracy: 0.001)
}
```

- [ ] **Step 2: テストを実行し、失敗することを確認する**

Global Constraints のユニットテストコマンドを実行する。
期待: `isFormulaPending` / `commitFormula` が未定義のためコンパイルエラー（`error: value of type 'ConvertViewModel' has no member 'commitFormula'`）。

- [ ] **Step 3: ViewModel を実装する**

- `resolveAmount(_:)`: 演算子を含む入力は評価せず `nil` を返す（エラーも立てない）。これで `convert()` は既存の early return を通り、`convertedAmount = nil` にしてレートだけ取りにいく。`FormulaEvaluator` の呼び出しはここから `commitFormula()` へ移る
- `commitFormula() async`:
  1. `isFormulaPending` でなければ何もしない
  2. 評価前の `inputAmount` を控え、`FormulaEvaluator.evaluate(_:)` を await する
  3. await 後に `inputAmount` が控えた値と違えば何もしない（Review Focus 3）
  4. 成功したら `inputAmount = NumberFormattingHelper.formatRawAmount(value, currencyCode: fromCurrency)`。負の値や長すぎる値は既存の `didSet` の検証で元に戻るので、特別扱いはいらない（Review Focus 1・2。テストで確認する）
  5. `FormulaError.divisionByZero` のときは `errorMessage = AppError.divisionByZero.errorDescription`。それ以外のエラー（書きかけの式）は何もしない
- `formattedResult` / `formattedInput`: Interfaces のとおり
- `swapCurrencies()` と `saveToHistory(context:)`: `formulaSubtotal ?? Double(inputAmount)` を `Double(inputAmount)` に戻す。`swapCurrencies()` 内の `formulaSubtotal = nil` を削除する。式を入力中は `prevConverted` が nil なので、既存の else 分岐（レートを消して再取得）にそのまま入る
- `formulaSubtotal` と `formulaExpression` を削除する。それらに付いていた「Task 4 review」のコメントも、意味がなくなったものは消す

- [ ] **Step 4: テストを実行し、通ることを確認する**

期待: `** TEST SUCCEEDED **`、失敗 0。ConvertScreen が `formulaExpression` を参照しているためビルドが通らない場合は、`ConvertScreen.swift` の `formulaRow` のブロック（:316-326 の `if let expression = viewModel.formulaExpression { ... }`）をこのタスクで削除する（設計どおり不要になる行）。

- [ ] **Step 5: コミット**

```bash
git add Kanverta/ViewModels/ConvertViewModel.swift KanvertaTests/ViewModels/ConvertViewModelTests.swift Kanverta/Views/Convert/ConvertScreen.swift
git commit -m "feat: 数式は = で確定したときだけ評価・換算する"
```

---

### Task 2: テンキーに「=」を足し、右端の列を5キーにする

**Files:**
- Modify: `Kanverta/Utilities/FormulaInputRules.swift`（`enum NumberKey` :7-12、`apply`）
- Modify: `Kanverta/Views/Shared/NumberPadView.swift`
- Modify: `Kanverta/Utilities/Constants.swift`（`enum Layout` :75-）
- Modify: `Kanverta/Views/Convert/ConvertScreen.swift:677`
- Modify: `Kanverta/Resources/*.lproj/Localizable.strings`（8言語）
- Test: `KanvertaTests/Views/NumberPadViewTests.swift`、`FormulaInputRules` の既存テスト（`grep -rl "FormulaInputRules.apply" KanvertaTests` で探す）

**Interfaces:**
- Consumes: Task 1 の `commitFormula() async`
- Produces:
  - `NumberKey.equals`
  - `struct KeypadLayout: Equatable { let digitRows: [[NumberKey]]; let operatorColumn: [NumberKey] }`（`NumberPadView.swift` 内に置く）
  - `static func keyLayout(showsOperators: Bool) -> KeypadLayout`（今の `[[NumberKey]]` を返す版を置き換える）
  - `NumberPadView.init(text:showsOperators:onCommit:)`。`onCommit: (() -> Void)? = nil`
  - アクセシビリティ識別子 `numpad.equals`

- [ ] **Step 1: テストを書く**

`NumberPadViewTests.swift`:
```swift
func testDefaultKeypadHasOriginalTwelveKeysAndNoOperators() {
    let layout = NumberPadView.keyLayout(showsOperators: false)
    XCTAssertEqual(layout.digitRows.flatMap { $0 }.count, 12)
    XCTAssertTrue(layout.operatorColumn.isEmpty, "トラベル画面に演算子や = を出してはいけない")
}

func testOperatorColumnIsDivideMultiplySubtractAddEquals() {
    let layout = NumberPadView.keyLayout(showsOperators: true)
    XCTAssertEqual(layout.operatorColumn,
                   [.op(.divide), .op(.multiply), .op(.subtract), .op(.add), .equals])
}

func testDigitRowsAreUnchangedWhenOperatorsAreShown() {
    XCTAssertEqual(NumberPadView.keyLayout(showsOperators: true).digitRows,
                   NumberPadView.keyLayout(showsOperators: false).digitRows,
                   "数字の 3×4 は演算子の有無で変えない")
}

func testOperatorKeyHeightKeepsTheKeypadHeight() {
    let h = AppConstants.Layout.numberPadButtonHeight   // 56
    let opH = NumberPadView.operatorKeyHeight(buttonHeight: h)
    XCTAssertEqual(opH * 5 + AppConstants.Layout.operatorColumnSpacing * 4,
                   h * 4 + AppConstants.Layout.numberPadRowSpacing * 3, accuracy: 0.001,
                   "右の列は左の4段と同じ高さに収める")
    XCTAssertGreaterThanOrEqual(opH, 44, "Apple の押しやすさの目安")
}
```
`testShowsOperatorsAddsAllFourOperators` は `testOperatorColumnIsDivideMultiplySubtractAddEquals` に置き換えて削除する。`testShowsOperatorsDefaultsToFalse` は残す。

`FormulaInputRules` のテストに追加する:
```swift
func testEqualsKeyDoesNotChangeTheText() {
    XCTAssertEqual(FormulaInputRules.apply(.equals, to: "2+3"), "2+3")
}
```

- [ ] **Step 2: テストを実行し、失敗することを確認する**

期待: `NumberKey.equals` / `KeypadLayout` / `operatorKeyHeight` が未定義のためコンパイルエラー。

- [ ] **Step 3: 実装する**

- `Constants.swift` の `Layout` に `static let numberPadRowSpacing: CGFloat = 10`（今の `VStack(spacing: 10)` / `HStack(spacing: 10)` をこれに置き換える）と `static let operatorColumnSpacing: CGFloat = 6` を足す
- `NumberKey` に `case equals` を足す。`FormulaInputRules.apply(.equals, to:)` は `text` をそのまま返す（評価は ViewModel の仕事）
- `NumberPadView.operatorKeyHeight(buttonHeight: CGFloat) -> CGFloat`（`static`）: `(4 × buttonHeight + 3 × numberPadRowSpacing − 4 × operatorColumnSpacing) ÷ 5`
- `body`: `HStack(spacing: numberPadRowSpacing)` の左に数字の `VStack`（今の行ループ）、右に `operatorColumn` の `VStack(spacing: operatorColumnSpacing)` を置く。`operatorColumn` が空なら右の列は出さない（トラベル画面は今と同じ見た目）。右の列のキーには `operatorKeyHeight(buttonHeight:)` を渡す。`@ScaledMetric` の `buttonHeight` から計算するので、大きい文字サイズでも左右の高さはそろう
- `.equals` キー: 背景は `Color.kanvertaAccent`、文字は白。記号は `=`。`handleTap` は `.equals` のとき `HapticManager.play(.light)` して `onCommit?()` を呼び、`text` は書き換えない
- アクセシビリティ: 識別子 `numpad.equals`、ラベルは新しいキー `accessibility.equals`
- `ConvertScreen.swift:677`: `NumberPadView(text: $viewModel.inputAmount, showsOperators: true, onCommit: { Task { await viewModel.commitFormula() } })`
- 8言語に `"accessibility.equals"` を追加する（`accessibility.divide` の行の近くに置く）:

| 言語 | 値 |
|---|---|
| en | `Equals` |
| ja | `イコール` |
| zh-Hans | `等于` |
| ko | `계산` |
| es | `Igual` |
| fr | `Égal` |
| de | `Gleich` |
| pt-BR | `Igual` |

- [ ] **Step 4: テストを実行し、通ることを確認する**

期待: `** TEST SUCCEEDED **`、失敗 0。

- [ ] **Step 5: コミット**

```bash
git add Kanverta/Utilities/FormulaInputRules.swift Kanverta/Views/Shared/NumberPadView.swift Kanverta/Utilities/Constants.swift Kanverta/Views/Convert/ConvertScreen.swift Kanverta/Resources KanvertaTests
git commit -m "feat: テンキーに = キーを追加し、右端の列を5キーにする"
```

---

### Task 3: チャートボタンを上のバーへ移し、ヘルプを直す

**Files:**
- Modify: `Kanverta/Views/Convert/ConvertScreen.swift`（toolbar :117-127、`rateInfoSection` のカプセルボタン :536-545）
- Modify: `Kanverta/Resources/*.lproj/Localizable.strings`（`help.formula.body`、8言語）

**Interfaces:**
- Produces: アクセシビリティ識別子 `chartButton`（Task 4 の UI テストが使う）

- [ ] **Step 1: チャートボタンを移す**

- `.topBarLeading` の `HStack(spacing: 12)` の中、`favoriteToggle` の後ろに `Button { showChart = true } label: { Image(systemName: "chart.line.uptrend.xyaxis") }` を足す。`.accessibilityIdentifier("chartButton")`、`.accessibilityLabel(String(localized: "convert.chart"))`
- `rateInfoSection` の中の `HStack(spacing: 12) { Button { showChart = true } ... }` のブロックを丸ごと削除する
- `help.chart.body` は「換算画面のチャートアイコン」という説明のままで、移動後も正しいので変えない

- [ ] **Step 2: `help.formula.body` を8言語で直す**

「自動的に換算」を「= を押すと計算して換算」に置き換える。文の残り（演算子の一覧、用途）は今のまま残す。

| 言語 | 新しい値 |
|---|---|
| ja | `金額の代わりに数式を入力できます。「100+50×2」と入力して = を押すと、計算結果が換算されます。\n\n使える演算子：+ − × ÷。複数の価格を合計してから換算したい時に便利です。` |
| en | `You can type a formula instead of a single amount. Enter \"100+50×2\" and tap = to convert the result.\n\nOperators: + − × ÷. Useful for totalling several prices before converting.` |
| zh-Hans | `可以输入算式来代替单个金额。输入“100+50×2”后点击 =，即可换算计算结果。\n\n可用运算符：+ − × ÷。适合先合计多个价格再换算。` |
| ko | `금액 대신 수식을 입력할 수 있습니다. \"100+50×2\"를 입력하고 = 를 누르면 계산 결과가 환산됩니다.\n\n사용 가능한 연산자: + − × ÷. 여러 가격을 합산한 뒤 환산할 때 편리합니다.` |
| es | `Puedes escribir una fórmula en lugar de un solo importe. Introduce \"100+50×2\" y pulsa = para convertir el resultado.\n\nOperadores: + − × ÷. Útil para sumar varios precios antes de convertir.` |
| fr | `Vous pouvez saisir une formule au lieu d'un montant unique. Tapez « 100+50×2 » puis appuyez sur = pour convertir le résultat.\n\nOpérateurs : + − × ÷. Pratique pour additionner plusieurs prix avant de convertir.` |
| de | `Sie können statt eines einzelnen Betrags eine Formel eingeben. Geben Sie „100+50×2“ ein und tippen Sie auf =, um das Ergebnis umzurechnen.\n\nOperatoren: + − × ÷. Praktisch, um mehrere Preise zu addieren und dann umzurechnen.` |
| pt-BR | `Você pode digitar uma fórmula em vez de um único valor. Digite \"100+50×2\" e toque em = para converter o resultado.\n\nOperadores: + − × ÷. Útil para somar vários preços antes de converter.` |

- [ ] **Step 3: ビルドとユニットテストを実行する**

期待: `** TEST SUCCEEDED **`、失敗 0（このタスクはユニットテストの対象を変えないので、回帰がないことの確認）。

- [ ] **Step 4: コミット**

```bash
git add Kanverta/Views/Convert/ConvertScreen.swift Kanverta/Resources
git commit -m "feat: チャートボタンを上のバーの ⭐ の右へ移し、数式ヘルプを = 方式に直す"
```

---

### Task 4: UI テストを直し、画面で確認する

**Files:**
- Modify: `KanvertaUITests/KanvertaUITests.swift`（`FormulaInputUITests` :183-260）

**Interfaces:**
- Consumes: `numpad.equals`（Task 2）、`chartButton`（Task 3）、`inputDisplay`（既存）

- [ ] **Step 1: `FormulaInputUITests.testFormulaScenarios` を書き換える**

`formulaRow` は無くなったので参照を消し、`inputDisplay` で確認する。シナリオ:
1. `1 2 0 + 3 5 + 4 8` → `inputDisplay` のラベルに `120+35+48` が含まれる。1秒待っても換算結果（`app.staticTexts["convertTo"]` 付近、既存の識別子を `grep -n accessibilityIdentifier Kanverta/Views/Convert/ConvertScreen.swift` で確認して使う）に `―` が出ている
2. 続けて `=` → `inputDisplay` のラベルに `203` が含まれ、`+` は含まれない
3. `1 2 × 3` → `inputDisplay` に `12×3`
4. `1 2 0 ÷ 0 =` → ゼロ除算の文言（`ゼロで割ることはできません。`）が出る
5. `1 2 0 +` → `=` を押してもエラーは出ず、`inputDisplay` は `120+` のまま

各シナリオで `attachScreenshot(named:)` を残す（既存の書き方に合わせる）。

`ConvertScreenUITests` か `NavigationUITests` に1つ追加する:
```swift
func testChartButtonInToolbarOpensChart() {
    let chart = app.buttons["chartButton"]
    XCTAssertTrue(chart.waitForExistence(timeout: 5))
    chart.tap()
    // チャートシートが開いたことを、RateChartView の既存の要素で確認する
}
```
確認に使う要素は `RateChartView.swift` の既存の識別子か期間ピッカーのボタン（例: `1W`）から選ぶ。

- [ ] **Step 2: UI テストを実行する**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && export DEVELOPER_DIR=/Applications/Xcode-26.3.app/Contents/Developer && xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator -destination 'platform=iOS Simulator,id=6FCCCC76-A96E-4D63-9AA5-E402D90A0C30' -only-testing:KanvertaUITests 2>&1 | grep -E "error:|Executed|TEST|failed" | tail -10
```
期待: `** TEST SUCCEEDED **`。メモリ不足で落ちた場合は、重いアプリを閉じてもらうようユーザーに頼み、勝手に再実行し続けない。

- [ ] **Step 3: ユニットテストの全件を実行する**

期待: `** TEST SUCCEEDED **`、失敗 0。件数は 477 から、Task 1・2 で増減した分を反映した値になる。

- [ ] **Step 4: 画面を目で確認する**

iPhone SE（第3世代）の iOS 18.6 シミュレータを作ってアプリを起動し、スクリーンショットを撮る（`xcrun simctl io <udid> screenshot <path>`）。
確認すること:
1. 上のバーの左に ⏱ ⭐ 📈、右に 📷 ⚙ が並び、タイトルと重ならない
2. テンキーの右の列に ÷ × − + = が並び、「=」がオレンジ色。左の数字の4段と上下の端がそろっている
3. 設定 → アクセシビリティ → 文字サイズを最大にしても（`xcrun simctl ui <udid> content_size accessibility-extra-extra-extra-large`）、テンキーの最下段が画面内にある
4. トラベル画面のテンキーは 3×4 のまま

- [ ] **Step 5: コミット**

```bash
git add KanvertaUITests/KanvertaUITests.swift
git commit -m "test: 数式の UI テストを = 方式に直し、チャートボタンのテストを追加する"
```
