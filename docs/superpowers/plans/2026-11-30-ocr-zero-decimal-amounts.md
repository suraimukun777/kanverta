# カメラで読んだ金額（小数のない通貨） Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 小数のない通貨では `1.234` を 1234 と読み、カメラで読んだ金額を `1234.00` ではなく `1234` の形で入力欄に入れる。

**Architecture:** `parseNumber` に省略可能な通貨コードを足し、小数のない通貨のときだけ「区切り1つ＋後ろ3桁」を桁区切りとして扱う。入力欄への書き方は「=」の書き戻しと同じ関数（名前を `formatAmountForInput` に変更）を使い、カメラのコールバックの処理は ViewModel に移す。

**Tech Stack:** Swift / XCTest

**Spec:** `docs/superpowers/specs/2026-11-30-ocr-zero-decimal-amounts-design.md`

## Global Constraints

- `DEVELOPER_DIR=/Applications/Xcode-26.3.app/Contents/Developer` を付けて xcodebuild を実行する。テストは iOS 18.6 のシミュレータ `6FCCCC76-A96E-4D63-9AA5-E402D90A0C30` で行う
- ユニットテストのコマンド: `cd /Users/kugeraihikaru/アプリ/app2/Kanverta && export DEVELOPER_DIR=/Applications/Xcode-26.3.app/Contents/Developer && xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator -destination 'platform=iOS Simulator,id=6FCCCC76-A96E-4D63-9AA5-E402D90A0C30' -only-testing:KanvertaTests 2>&1 | grep -E "error:|Executed|TEST" | tail -5`
- 小数のある通貨の読み方は変えない（既存の parseNumber テストはすべて変更なしで通ること）
- 新しいファイルは作らない

## Review Focus

1. **小数のない通貨で、後ろが3桁でない区切り（`1.5`、`1.23`）**: 今と同じ値のまま → Task 1 の `testZeroDecimalCurrencyKeepsNonGroupingSeparator`
2. **小数のない通貨で、区切りが2回以上、または両方の区切りがある**（`1.234.567`、`1.234,56`）: 今と同じ値 → Task 1 の `testZeroDecimalCurrencyLeavesMultiSeparatorParsingAlone`
3. **通貨コードを渡さない呼び出し、小数のある通貨**: `1.234` は 1.234 のまま → Task 1 の `testDecimalCurrencyKeepsAmbiguousDot`
4. **カメラで読んだ暗号通貨の小さい値**（BTC 0.00123）: 消えずに入る → Task 2 の `testApplyScannedValueKeepsCryptoDecimals`
5. **カメラで読んだ値が入力欄の上限（15文字）を超える**: 今と同じく `batchUpdate` 経由で入り、検証は受けない（既存の動き。変えない）

---

### Task 1: 小数のない通貨の桁区切り

**Files:**
- Modify: `Kanverta/Utilities/NumberFormattingHelper.swift`（`parseNumber` :119-）
- Modify: `Kanverta/Views/Camera/CameraFullScreenView.swift:65`
- Test: `KanvertaTests/Utilities/NumberFormattingHelperTests.swift`

**Interfaces:**
- Produces: `static func parseNumber(_ string: String, currencyCode: String? = nil) -> Double?`

- [ ] **Step 1: テストを書く**

```swift
func testZeroDecimalCurrencyReadsSingleDotWithThreeDigitsAsGrouping() {
    XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234", currencyCode: "JPY"), 1234)
    XCTAssertEqual(NumberFormattingHelper.parseNumber("12.345", currencyCode: "KRW"), 12345)
    XCTAssertEqual(NumberFormattingHelper.parseNumber("¥1.234", currencyCode: "JPY"), 1234)
}

func testZeroDecimalCurrencyReadsSingleCommaWithThreeDigitsAsGrouping() {
    XCTAssertEqual(NumberFormattingHelper.parseNumber("1,234", currencyCode: "JPY"), 1234)
}

func testZeroDecimalCurrencyKeepsNonGroupingSeparator() {
    XCTAssertEqual(NumberFormattingHelper.parseNumber("1.5", currencyCode: "JPY"), 1.5)
    XCTAssertEqual(NumberFormattingHelper.parseNumber("1,23", currencyCode: "JPY"), 1.23)
}

func testZeroDecimalCurrencyLeavesMultiSeparatorParsingAlone() {
    XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234.567", currencyCode: "JPY"), 1234567)
    XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234,56", currencyCode: "JPY"), 1234.56)
}

func testDecimalCurrencyKeepsAmbiguousDot() {
    XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234", currencyCode: "USD"), 1.234)
    XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234", currencyCode: "EUR"), 1.234)
}
```

- [ ] **Step 2: 実行して失敗を確認する**（`currencyCode:` 引数が未定義でコンパイルエラー）
- [ ] **Step 3: 実装する**: 区切りの判定の直前に、`currencyCode` が `AppConstants.Currency.zeroDecimalCurrencies` に含まれ、区切りが `.` か `,` の1つだけで、その後ろがちょうど3桁の数字なら、区切りを取り除いて `Double` にする。それ以外は今のロジックへ進む。`CameraFullScreenView.handleTappedText` は `parseNumber(text, currencyCode: fromCurrency)` を呼ぶ
- [ ] **Step 4: 実行して全件通ることを確認する**（既存の parseNumber テストも含む）
- [ ] **Step 5: コミット** `feat: 小数のない通貨では値札の 1.234 を 1234 と読む`

---

### Task 2: カメラで読んだ金額の入力欄への書き方

**Files:**
- Modify: `Kanverta/Utilities/NumberFormattingHelper.swift`（`formatCommittedFormulaValue` → `formatAmountForInput`）
- Modify: `Kanverta/ViewModels/ConvertViewModel.swift`（`commitFormula` の呼び出し、`applyScannedValue` を追加）
- Modify: `Kanverta/Views/Convert/ConvertScreen.swift:212`
- Test: `KanvertaTests/ViewModels/ConvertViewModelTests.swift`

**Interfaces:**
- Produces: `static func formatAmountForInput(_ value: Double, currencyCode: String) -> String`、`func applyScannedValue(_ value: Double, from: String, to: String)`

- [ ] **Step 1: テストを書く**（`makeFormulaViewModel()` を使う）

```swift
func testApplyScannedValueWritesZeroDecimalCurrencyWithoutDecimals() {
    let sut = makeFormulaViewModel()
    sut.applyScannedValue(1234, from: "JPY", to: "USD")
    XCTAssertEqual(sut.fromCurrency, "JPY")
    XCTAssertEqual(sut.toCurrency, "USD")
    XCTAssertEqual(sut.inputAmount, "1234")
}

func testApplyScannedValueDropsTrailingZeros() {
    let sut = makeFormulaViewModel()
    sut.applyScannedValue(12.5, from: "USD", to: "JPY")
    XCTAssertEqual(sut.inputAmount, "12.5")
}

func testApplyScannedValueKeepsCryptoDecimals() {
    let sut = makeFormulaViewModel()
    sut.applyScannedValue(0.00123, from: "BTC", to: "USD")
    XCTAssertEqual(sut.inputAmount, "0.00123")
}
```

- [ ] **Step 2: 実行して失敗を確認する**（`applyScannedValue` が未定義）
- [ ] **Step 3: 実装する**: `formatCommittedFormulaValue` を `formatAmountForInput` に改名（呼び出し元も）。`applyScannedValue` は `batchUpdate(from:to:amount:)` に `formatAmountForInput(value, currencyCode: from)` を渡す。`ConvertScreen` のカメラのコールバックは `viewModel.applyScannedValue(value, from: fromCode, to: toCode)` にする
- [ ] **Step 4: 実行して全件通ることを確認する**
- [ ] **Step 5: コミット** `fix: カメラで読んだ金額を通貨の桁数に合わせて入力欄に入れる`
