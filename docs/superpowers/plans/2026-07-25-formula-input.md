# 数式入力 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 完成済みの `FormulaParser` に入口を付け、換算画面で `120+35+48` のような式を入力できるようにする。

**Architecture:** 入力規則とパイプライン実行を、UI を通さずテストできる2つの純粋な型に切り出す。`NumberPadView` は4列化して演算子キーを持ち、規則の適用を `FormulaInputRules` に委譲する。`ConvertViewModel` は入力に演算子が含まれるときだけ評価経路に入り、得た小計を既存の換算経路にそのまま流す。`Services/FormulaParser/` は変更しない。

**Tech Stack:** Swift 5.9 / SwiftUI / XCTest / XcodeGen 2.44.1

**元仕様:** `docs/superpowers/specs/2026-07-25-formula-input-design.md`

## Global Constraints

- **Swift 5.9**、デプロイターゲット iOS 17.0
- **テストは XCTest**（Swift Testing ではない）。`@testable import Kanverta`
- **ローカライズは8言語すべて** — `en`, `ja`, `zh-Hans`, `ko`, `es`, `fr`, `de`, `pt-BR`（`Kanverta/Resources/<lang>.lproj/Localizable.strings`）。編集後に `plutil -lint` で検証する
- **`Services/FormulaParser/` の4ファイルは変更しない。** 既存85件のテストが通り続けること
- **合格基準: 404件以上が全て通ること（失敗0）。** 失敗はすべて自分の変更が原因
- **ファイル追加後は `xcodegen generate`** を実行する（プロジェクトはソース走査で生成される）

### 共通コマンド

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && xcodegen generate

xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests 2>&1 | tail -30
```

1回2〜5分かかる。特定テストのみは `-only-testing:KanvertaTests/<Class>/<method>`。

シミュレータは作成済み: `iPhone 16`（iOS 18.6）、`iPhone SE (3rd generation)`（UDID `AD1ADC89-70B1-404C-B1E7-1B402DE8B4CF`）。

---

### Task 1: 入力規則

**Files:**
- Create: `Kanverta/Utilities/FormulaInputRules.swift`
- Modify: `Kanverta/Views/Shared/NumberPadView.swift:51-55`（`NumberKey` を削除。Task 1 では定義の移動のみ）
- Test: `KanvertaTests/Utilities/FormulaInputRulesTests.swift`

**Interfaces:**
- Produces: `enum NumberKey: Hashable` — `case digit(String)`, `case decimal`, `case backspace`, `case op(Operator)`
- Produces: `enum FormulaInputRules` — `static func apply(_ key: NumberKey, to text: String) -> String`, `static func containsOperator(_ text: String) -> Bool`, `static func isValidExpression(_ text: String) -> Bool`, `static func displayString(_ text: String) -> String`, `static func numberSegments(of text: String) -> [String]`

`Operator` は `Kanverta/Services/FormulaParser/FormulaModels.swift` の既存 enum（`rawValue` は `+` `-` `*` `/`）。

`NumberKey` は現在 `NumberPadView.swift:51` で `private enum` として宣言されている。この Task で新ファイルへ移し、`private` を外す。

- [ ] **Step 1: 失敗するテストを書く**

`KanvertaTests/Utilities/FormulaInputRulesTests.swift` を新規作成:

```swift
import XCTest
@testable import Kanverta

final class FormulaInputRulesTests: XCTestCase {

    // MARK: - 数字と小数点

    func testDigitsAppend() {
        XCTAssertEqual(FormulaInputRules.apply(.digit("1"), to: ""), "1")
        XCTAssertEqual(FormulaInputRules.apply(.digit("2"), to: "1"), "12")
    }

    func testLeadingDecimalInsertsZero() {
        XCTAssertEqual(FormulaInputRules.apply(.decimal, to: ""), "0.")
    }

    func testSecondDecimalInSameNumberIsIgnored() {
        XCTAssertEqual(FormulaInputRules.apply(.decimal, to: "1.5"), "1.5")
    }

    /// 小数点は「数値ごとに1つ」。1.5+2 の 2 には打てる。
    func testDecimalAllowedInSecondNumber() {
        XCTAssertEqual(FormulaInputRules.apply(.decimal, to: "1.5+2"), "1.5+2.")
    }

    func testDecimalAfterOperatorInsertsZero() {
        XCTAssertEqual(FormulaInputRules.apply(.decimal, to: "120+"), "120+0.")
    }

    // MARK: - 演算子

    func testLeadingOperatorIsIgnored() {
        XCTAssertEqual(FormulaInputRules.apply(.op(.add), to: ""), "")
    }

    func testOperatorAppends() {
        XCTAssertEqual(FormulaInputRules.apply(.op(.add), to: "120"), "120+")
    }

    /// 打ち間違いの訂正が自然にできるよう、演算子の直後の演算子は置換する。
    func testConsecutiveOperatorReplaces() {
        XCTAssertEqual(FormulaInputRules.apply(.op(.multiply), to: "120+"), "120*")
    }

    /// "1." のまま演算子を打たれたら 0 を補って式を壊さない。
    func testOperatorAfterTrailingDecimalCompletesNumber() {
        XCTAssertEqual(FormulaInputRules.apply(.op(.add), to: "1."), "1.0+")
    }

    // MARK: - 削除

    func testBackspaceRemovesLastCharacter() {
        XCTAssertEqual(FormulaInputRules.apply(.backspace, to: "120+"), "120")
    }

    func testBackspaceOnEmptyIsNoOp() {
        XCTAssertEqual(FormulaInputRules.apply(.backspace, to: ""), "")
    }

    // MARK: - containsOperator

    func testContainsOperator() {
        XCTAssertFalse(FormulaInputRules.containsOperator("1234.5"))
        XCTAssertTrue(FormulaInputRules.containsOperator("120+35"))
        XCTAssertTrue(FormulaInputRules.containsOperator("12*3"))
    }

    // MARK: - numberSegments

    func testNumberSegments() {
        XCTAssertEqual(FormulaInputRules.numberSegments(of: "120+35*2"), ["120", "35", "2"])
        XCTAssertEqual(FormulaInputRules.numberSegments(of: "120+"), ["120", ""])
        XCTAssertEqual(FormulaInputRules.numberSegments(of: "5"), ["5"])
    }

    // MARK: - isValidExpression

    func testPlainNumberIsValid() {
        XCTAssertTrue(FormulaInputRules.isValidExpression("1234.5"))
    }

    /// 現行の isValidInput は「文字列全体で小数点1つまで」なのでこれを弾く。
    /// 数値ごとの判定に変わったことを固定する。
    func testTwoDecimalsInDifferentNumbersIsValid() {
        XCTAssertTrue(FormulaInputRules.isValidExpression("1.5+2.5"))
    }

    func testTrailingOperatorIsValidBecauseItIsUnfinished() {
        XCTAssertTrue(FormulaInputRules.isValidExpression("120+"))
    }

    func testEmptyIsValid() {
        XCTAssertTrue(FormulaInputRules.isValidExpression(""))
    }

    func testTwoDecimalsInSameNumberIsInvalid() {
        XCTAssertFalse(FormulaInputRules.isValidExpression("1.5.5"))
    }

    func testConsecutiveOperatorsAreInvalid() {
        XCTAssertFalse(FormulaInputRules.isValidExpression("120+*35"))
    }

    func testLeadingOperatorIsInvalid() {
        XCTAssertFalse(FormulaInputRules.isValidExpression("+120"))
    }

    func testLettersAreInvalid() {
        XCTAssertFalse(FormulaInputRules.isValidExpression("120EUR"))
    }

    // MARK: - displayString

    /// 内部表現は Tokenizer が読める * / - だが、画面には × ÷ − を出す。
    func testDisplayStringRewritesOperators() {
        XCTAssertEqual(FormulaInputRules.displayString("12*3/4-1+2"), "12×3÷4−1+2")
    }
}
```

- [ ] **Step 2: テストが失敗することを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && xcodegen generate && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests/FormulaInputRulesTests 2>&1 | tail -20
```

期待: コンパイルエラー `cannot find 'FormulaInputRules' in scope`

- [ ] **Step 3: 実装する**

`Kanverta/Utilities/FormulaInputRules.swift` を新規作成:

```swift
import Foundation

/// A key on the conversion keypad.
///
/// Lives here rather than in `NumberPadView` so `FormulaInputRules` can take it
/// as a parameter and be tested without going through the view.
enum NumberKey: Hashable {
    case digit(String)
    case decimal
    case backspace
    case op(Operator)
}

/// Applies keypad input to the expression string.
///
/// The rules keep the string in a state the parser can always handle: either a
/// complete expression or one that is merely unfinished. Malformed input — a
/// leading operator, two operators in a row, two dots in one number — is
/// prevented at the keypad instead of being reported afterwards. That is how
/// calculators behave, and it means a half-typed expression never produces an
/// error message.
enum FormulaInputRules {

    // MARK: - Applying a key

    static func apply(_ key: NumberKey, to text: String) -> String {
        switch key {
        case .digit(let digit):
            return text + digit
        case .decimal:
            return applyDecimal(to: text)
        case .backspace:
            return text.isEmpty ? text : String(text.dropLast())
        case .op(let op):
            return applyOperator(op, to: text)
        }
    }

    // MARK: - Inspecting

    static func containsOperator(_ text: String) -> Bool {
        text.contains(where: isOperatorCharacter)
    }

    /// The numbers between the operators. A trailing operator yields a trailing
    /// empty segment, which is how "unfinished" is represented.
    static func numberSegments(of text: String) -> [String] {
        var segments: [String] = []
        var current = ""
        for character in text {
            if isOperatorCharacter(character) {
                segments.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        segments.append(current)
        return segments
    }

    /// Whether the string is something this keypad could have produced.
    ///
    /// An unfinished expression ("120+") is valid — the user is still typing.
    /// Only shapes the keypad cannot produce are rejected.
    static func isValidExpression(_ text: String) -> Bool {
        if text.isEmpty { return true }
        guard text.count <= AppConstants.Limits.maxInputLength else { return false }
        guard text.allSatisfy({ $0.isNumber || $0 == "." || isOperatorCharacter($0) }) else {
            return false
        }
        if let first = text.first, isOperatorCharacter(first) { return false }

        var previousWasOperator = false
        for character in text {
            let isOperator = isOperatorCharacter(character)
            if isOperator && previousWasOperator { return false }
            previousWasOperator = isOperator
        }

        return numberSegments(of: text).allSatisfy { segment in
            segment.filter { $0 == "." }.count <= 1
        }
    }

    /// Rewrites the stored expression for display. The string handed to the
    /// tokenizer uses `*` `/` `-`; the screen shows `×` `÷` `−`.
    static func displayString(_ text: String) -> String {
        text
            .replacingOccurrences(of: Operator.multiply.rawValue, with: "×")
            .replacingOccurrences(of: Operator.divide.rawValue, with: "÷")
            .replacingOccurrences(of: Operator.subtract.rawValue, with: "−")
    }

    // MARK: - Private

    private static func isOperatorCharacter(_ character: Character) -> Bool {
        Operator(rawValue: String(character)) != nil
    }

    /// The number currently being edited: everything after the last operator.
    private static func currentNumberSegment(of text: String) -> String {
        numberSegments(of: text).last ?? ""
    }

    private static func applyDecimal(to text: String) -> String {
        let current = currentNumberSegment(of: text)
        if current.contains(".") { return text }
        // "." alone reads as 0.something, and so does "120+." — insert the zero
        // so the tokenizer never sees a bare dot.
        return current.isEmpty ? text + "0." : text + "."
    }

    private static func applyOperator(_ op: Operator, to text: String) -> String {
        guard let last = text.last else { return text }  // leading operator: ignore
        if isOperatorCharacter(last) {
            return String(text.dropLast()) + op.rawValue  // replace, so typos self-correct
        }
        if last == "." {
            return text + "0" + op.rawValue  // "1." + "+" -> "1.0+"
        }
        return text + op.rawValue
    }
}
```

- [ ] **Step 4: `NumberPadView` から `NumberKey` の重複定義を削除**

`Kanverta/Views/Shared/NumberPadView.swift` の51-55行:

```swift
private enum NumberKey: Hashable {
    case digit(String)
    case decimal
    case backspace
}
```

を丸ごと削除する。`NumberPadView` はこの Task ではまだ演算子を扱わないが、`FormulaInputRules` 側の定義を使うようになる。`handleTap` の `switch` は `.op` を扱っていないため、`default: break` ではなく **`case .op: break`** を明示的に足すこと（将来ケースが増えたときにコンパイラに検出させるため）。

- [ ] **Step 5: テストが通ることを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests 2>&1 | tail -20
```

期待: `TEST SUCCEEDED`。新規24件が通り、既存も全て通ること

- [ ] **Step 6: コミット**

```bash
git add Kanverta/Utilities/FormulaInputRules.swift \
        Kanverta/Views/Shared/NumberPadView.swift \
        KanvertaTests/Utilities/FormulaInputRulesTests.swift Kanverta.xcodeproj
git commit -m "feat: 数式入力の入力規則を追加"
```

---

### Task 2: 評価パイプライン

**Files:**
- Create: `Kanverta/Services/FormulaEvaluator.swift`
- Test: `KanvertaTests/Services/FormulaEvaluatorTests.swift`

**Interfaces:**
- Consumes: `Tokenizer`, `Parser`, `Evaluator`, `ConversionProvider`, `FormulaError`（すべて `Services/FormulaParser/` の既存型）
- Produces: `enum FormulaEvaluator` — `static func evaluate(_ expression: String) async throws -> Double`

**なぜ `ConversionProvider` が no-op でよいか**: 通貨はピッカーで固定され、式に単位が現れない。`Evaluator.evaluate` は `detectTargetUnit` が nil を返すと純粋算術の経路に入り（`Evaluator.swift:21-30`）、`provider.convert` を一度も呼ばない。`CurrencyService` とのアダプタは不要。

- [ ] **Step 1: 失敗するテストを書く**

`KanvertaTests/Services/FormulaEvaluatorTests.swift` を新規作成:

```swift
import XCTest
@testable import Kanverta

final class FormulaEvaluatorTests: XCTestCase {

    func testAddition() async throws {
        let value = try await FormulaEvaluator.evaluate("120+35+48")
        XCTAssertEqual(value, 203, accuracy: 0.001)
    }

    func testSubtraction() async throws {
        let value = try await FormulaEvaluator.evaluate("100-40")
        XCTAssertEqual(value, 60, accuracy: 0.001)
    }

    func testMultiplication() async throws {
        let value = try await FormulaEvaluator.evaluate("12*3")
        XCTAssertEqual(value, 36, accuracy: 0.001)
    }

    func testDivision() async throws {
        let value = try await FormulaEvaluator.evaluate("120/4")
        XCTAssertEqual(value, 30, accuracy: 0.001)
    }

    func testOperatorPrecedence() async throws {
        let value = try await FormulaEvaluator.evaluate("2+3*4")
        XCTAssertEqual(value, 14, accuracy: 0.001)
    }

    func testDecimals() async throws {
        let value = try await FormulaEvaluator.evaluate("1.5+2.25")
        XCTAssertEqual(value, 3.75, accuracy: 0.001)
    }

    func testPlainNumber() async throws {
        let value = try await FormulaEvaluator.evaluate("1234.5")
        XCTAssertEqual(value, 1234.5, accuracy: 0.001)
    }

    /// キーパッドでは防げない唯一の失敗。UI 側でエラー表示に繋ぐ。
    func testDivisionByZeroThrows() async {
        do {
            _ = try await FormulaEvaluator.evaluate("120/0")
            XCTFail("ゼロ除算は throw するべき")
        } catch let error as FormulaError {
            guard case .divisionByZero = error else {
                return XCTFail("divisionByZero を期待したが \(error)")
            }
        } catch {
            XCTFail("FormulaError を期待したが \(error)")
        }
    }

    /// 入力途中。エラーではあるが UI では無視される。
    func testUnfinishedExpressionThrows() async {
        do {
            _ = try await FormulaEvaluator.evaluate("120+")
            XCTFail("未完成の式は throw するべき")
        } catch {
            // 型は問わない。UI 側は divisionByZero 以外を無視する
        }
    }
}
```

- [ ] **Step 2: テストが失敗することを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && xcodegen generate && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests/FormulaEvaluatorTests 2>&1 | tail -20
```

期待: コンパイルエラー `cannot find 'FormulaEvaluator' in scope`

- [ ] **Step 3: 実装する**

`Kanverta/Services/FormulaEvaluator.swift` を新規作成:

```swift
import Foundation

/// Runs the FormulaParser pipeline for single-currency arithmetic.
///
/// The currency comes from the picker, so the expression never contains units.
/// `Evaluator` takes its pure-arithmetic path in that case and never calls the
/// conversion provider — which is why the no-op below is sufficient and no
/// adapter to `CurrencyService` is needed.
enum FormulaEvaluator {

    private struct NoOpProvider: ConversionProvider {
        func convert(value: Double, fromUnit: String, toUnit: String) async throws -> Double {
            // Unreachable for unit-free expressions. Throwing rather than
            // returning a made-up number means a future change that does put
            // units in the expression fails loudly instead of silently
            // producing a wrong conversion.
            throw FormulaError.conversionFailed("Units are not supported in keypad input")
        }
    }

    /// - Throws: `FormulaError`. `divisionByZero` is worth surfacing to the
    ///   user; the rest generally mean the expression is unfinished.
    static func evaluate(_ expression: String) async throws -> Double {
        var tokenizer = Tokenizer(input: expression)
        let tokens = try tokenizer.tokenize()
        var parser = Parser(tokens: tokens)
        let ast = try parser.parse()
        var evaluator = Evaluator(provider: NoOpProvider())
        return try await evaluator.evaluate(node: ast, expression: expression).value
    }
}
```

- [ ] **Step 4: テストが通ることを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests 2>&1 | tail -20
```

期待: `TEST SUCCEEDED`、新規10件が通ること

- [ ] **Step 5: コミット**

```bash
git add Kanverta/Services/FormulaEvaluator.swift KanvertaTests/Services/FormulaEvaluatorTests.swift Kanverta.xcodeproj
git commit -m "feat: 数式評価パイプラインを追加"
```

---

### Task 3: キーパッドの4列化

**Files:**
- Modify: `Kanverta/Views/Shared/NumberPadView.swift`
- Modify: `Kanverta/Resources/{en,ja,zh-Hans,ko,es,fr,de,pt-BR}.lproj/Localizable.strings`

**Interfaces:**
- Consumes: Task 1 の `NumberKey`, `FormulaInputRules.apply(_:to:)`

**高さを増やさないこと**が要件。演算子を5行目ではなく4列目に置く理由がそこにある。直前のコミット `d59bb32` で「大きい文字サイズでテンキーが画面外に出る」問題を修正しており、行を足すとその制約に逆行する。

- [ ] **Step 1: ローカライズを8言語に追加**

各 `Kanverta/Resources/<lang>.lproj/Localizable.strings` の末尾に追加。

`en.lproj`:
```
"accessibility.add" = "Plus";
"accessibility.subtract" = "Minus";
"accessibility.multiply" = "Multiply";
"accessibility.divide" = "Divide";
```

`ja.lproj`:
```
"accessibility.add" = "たす";
"accessibility.subtract" = "ひく";
"accessibility.multiply" = "かける";
"accessibility.divide" = "わる";
```

`zh-Hans.lproj`:
```
"accessibility.add" = "加";
"accessibility.subtract" = "减";
"accessibility.multiply" = "乘";
"accessibility.divide" = "除";
```

`ko.lproj`:
```
"accessibility.add" = "더하기";
"accessibility.subtract" = "빼기";
"accessibility.multiply" = "곱하기";
"accessibility.divide" = "나누기";
```

`es.lproj`:
```
"accessibility.add" = "Más";
"accessibility.subtract" = "Menos";
"accessibility.multiply" = "Multiplicar";
"accessibility.divide" = "Dividir";
```

`fr.lproj`:
```
"accessibility.add" = "Plus";
"accessibility.subtract" = "Moins";
"accessibility.multiply" = "Multiplier";
"accessibility.divide" = "Diviser";
```

`de.lproj`:
```
"accessibility.add" = "Plus";
"accessibility.subtract" = "Minus";
"accessibility.multiply" = "Mal";
"accessibility.divide" = "Geteilt durch";
```

`pt-BR.lproj`:
```
"accessibility.add" = "Mais";
"accessibility.subtract" = "Menos";
"accessibility.multiply" = "Multiplicar";
"accessibility.divide" = "Dividir";
```

検証: `plutil -lint Kanverta/Resources/*.lproj/Localizable.strings`

- [ ] **Step 2: キー配列を4列にする**

`NumberPadView.swift` の `keys` を置き換え:

```swift
    private let keys: [[NumberKey]] = [
        [.digit("1"), .digit("2"), .digit("3"), .op(.divide)],
        [.digit("4"), .digit("5"), .digit("6"), .op(.multiply)],
        [.digit("7"), .digit("8"), .digit("9"), .op(.subtract)],
        [.decimal, .digit("0"), .backspace, .op(.add)],
    ]
```

- [ ] **Step 3: 入力処理を `FormulaInputRules` に委譲する**

`handleTap` を置き換え:

```swift
    private func handleTap(_ key: NumberKey) {
        HapticManager.play(.light)
        text = FormulaInputRules.apply(key, to: text)
    }
```

これで `NumberPadView` から入力規則の知識が消え、規則は `FormulaInputRules` の1箇所だけになる。

- [ ] **Step 4: 演算子キーの見た目とラベルを実装する**

`NumberKeyButton` の `Group { switch key { ... } }` に演算子のケースを追加:

```swift
                case .op(let op):
                    Text(FormulaInputRules.displayString(op.rawValue))
                        .font(.title.weight(.medium))
                        .foregroundStyle(Color.kanvertaAccent)
```

`accessibilityIdentifierForKey` に追加:

```swift
        case .op(let op):
            switch op {
            case .add: "numpad.add"
            case .subtract: "numpad.subtract"
            case .multiply: "numpad.multiply"
            case .divide: "numpad.divide"
            }
```

`accessibilityLabelForKey` に追加:

```swift
        case .op(let op):
            switch op {
            case .add: Text(String(localized: "accessibility.add"))
            case .subtract: Text(String(localized: "accessibility.subtract"))
            case .multiply: Text(String(localized: "accessibility.multiply"))
            case .divide: Text(String(localized: "accessibility.divide"))
            }
```

- [ ] **Step 5: テストが通ることを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests 2>&1 | tail -20
```

期待: `TEST SUCCEEDED`

- [ ] **Step 6: iPhone SE で高さが増えていないことを実測する**

```bash
SE=AD1ADC89-70B1-404C-B1E7-1B402DE8B4CF
cd /Users/kugeraihikaru/アプリ/app2/Kanverta
xcrun simctl bootstatus $SE -b
xcodebuild -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator \
  -destination "id=$SE" -configuration Debug build 2>&1 | tail -3
APP=$(find ~/Library/Developer/Xcode/DerivedData -name "Kanverta.app" -path "*Debug-iphonesimulator*" | head -1)
xcrun simctl install $SE "$APP"
xcrun simctl ui $SE content_size accessibility-large
xcrun simctl launch $SE com.kanverta.app
sleep 10
xcrun simctl io $SE screenshot /tmp/formula-se.png
```

スクリーンショットを見て、**4行すべて（`. 0 ⌫ +` を含む）が表示されている**ことを確認する。1行でも隠れていれば高さが増えているので、その旨を報告すること。ボタンが細くなること自体は想定内（SE で 99pt → 72pt、最小タップ領域 44pt は上回る）。

- [ ] **Step 7: コミット**

```bash
git add Kanverta/Views/Shared/NumberPadView.swift Kanverta/Resources
git commit -m "feat: テンキーに演算子キーを追加（4列化）"
```

---

### Task 4: ViewModel の評価経路

**Files:**
- Modify: `Kanverta/ViewModels/ConvertViewModel.swift`
- Test: `KanvertaTests/ViewModels/ConvertViewModelTests.swift`（末尾に追記）

**Interfaces:**
- Consumes: Task 1 の `FormulaInputRules`、Task 2 の `FormulaEvaluator`
- Produces: `ConvertViewModel.formulaSubtotal: Double?`（`private(set)`）
- Produces: `ConvertViewModel.formulaExpression: String?`（表示用。演算子を含むときだけ非 nil）

**⚠️ `isValidInput` の変更**（`:249-256`）。現状:

```swift
private static let allowedInputCharacters = CharacterSet(charactersIn: "0123456789.")

private func isValidInput(_ text: String) -> Bool {
    if text.isEmpty { return true }
    if text.count > AppConstants.Limits.maxInputLength { return false }
    guard text.unicodeScalars.allSatisfy({ Self.allowedInputCharacters.contains($0) }) else { return false }
    let dotCount = text.filter { $0 == "." }.count
    if dotCount > 1 { return false }
    return true
}
```

小数点を**文字列全体で1個**に制限しているため `1.5+2.5` を弾く。判定を `FormulaInputRules.isValidExpression` に委譲し、規則が2箇所に分かれないようにする。

- [ ] **Step 1: 失敗するテストを書く**

`KanvertaTests/ViewModels/ConvertViewModelTests.swift` の末尾（クラスの閉じ括弧の直前）に追記:

```swift
    // MARK: - 数式入力

    func testFormulaWithTwoDecimalsIsAccepted() {
        // 旧 isValidInput は文字列全体で小数点1つまでだったのでこれを弾いた。
        vm.inputAmount = "1.5+2.5"
        XCTAssertEqual(vm.inputAmount, "1.5+2.5")
    }

    func testPlainNumberHasNoFormulaExpression() {
        vm.inputAmount = "1234"
        XCTAssertNil(vm.formulaExpression)
    }

    func testFormulaExpressionUsesDisplayOperators() {
        vm.inputAmount = "12*3"
        XCTAssertEqual(vm.formulaExpression, "12×3")
    }

    /// `convert()` を呼ぶテストは MockCurrencyService を注入すること。
    /// setUp の共有 `vm` は DIContainer 経由で実 CurrencyService を解決するため、
    /// ネットワークに出て遅く不安定になる。とくに未完成の式は resolveAmount が
    /// nil を返して early return し、そこから refreshRate() が走る。オフライン
    /// では refreshRate() の catch が errorMessage を立てるので、
    /// 「入力途中はエラーではない」の検証が実 サービスでは成立しない。
    private func makeFormulaViewModel() -> ConvertViewModel {
        ConvertViewModel(
            service: MockCurrencyService(rates: ["JPY": 150.0]),
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "USD", to: "JPY")
            )
        )
    }

    func testFormulaProducesSubtotal() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "120+35+48"
        await sut.convert()
        XCTAssertEqual(sut.formulaSubtotal ?? 0, 203, accuracy: 0.001)
    }

    func testUnfinishedFormulaProducesNoSubtotalAndNoError() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "120+"
        await sut.convert()
        XCTAssertNil(sut.formulaSubtotal)
        XCTAssertNil(sut.errorMessage, "入力途中はエラーではない")
    }

    func testDivisionByZeroSetsErrorMessage() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "120/0"
        await sut.convert()
        XCTAssertNil(sut.formulaSubtotal)
        XCTAssertNotNil(sut.errorMessage, "ゼロ除算はキーパッドで防げないのでエラーを出す")
    }

    func testSubtotalFeedsTheConversion() async {
        let sut = makeFormulaViewModel()
        sut.inputAmount = "2+3"
        await sut.convert()

        XCTAssertEqual(sut.formulaSubtotal ?? 0, 5, accuracy: 0.001)
        XCTAssertEqual(sut.convertedAmount ?? 0, 750, accuracy: 0.001, "5 USD が換算に流れる")
    }

    /// 履歴に残るのは式ではなく評価後の値。仕様 5.6。
    func testHistoryRecordsTheEvaluatedValueNotTheExpression() async throws {
        let sut = makeFormulaViewModel()
        sut.modelContext = container.mainContext
        sut.inputAmount = "2+3"
        await sut.convert()

        let entries = try container.mainContext.fetch(FetchDescriptor<ConversionHistory>())
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.fromValue ?? 0, 5, accuracy: 0.001)
    }
```

- [ ] **Step 2: テストが失敗することを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests/ConvertViewModelTests/testFormulaWithTwoDecimalsIsAccepted 2>&1 | tail -20
```

期待: FAIL。`isValidInput` が `1.5+2.5` を弾き `inputAmount` が空のままになる

- [ ] **Step 3: 状態と表示用プロパティを追加する**

`ConvertViewModel` の `private(set) var rate: Double?` の隣に追加:

```swift
    /// The value a formula evaluates to. nil when the input is a plain number
    /// or the expression is still unfinished.
    private(set) var formulaSubtotal: Double?
```

`formattedResult` の隣に追加:

```swift
    /// The expression as typed, rewritten for display (`*` becomes `×`).
    /// nil when the input is a plain number, so the formula line stays hidden
    /// during ordinary use.
    var formulaExpression: String? {
        guard FormulaInputRules.containsOperator(inputAmount) else { return nil }
        return FormulaInputRules.displayString(inputAmount)
    }
```

`formattedInput` を置き換え:

```swift
    var formattedInput: String {
        // With a formula the big slot shows what it evaluates to; the raw
        // expression appears on its own line above.
        if let subtotal = formulaSubtotal {
            return NumberFormattingHelper.formatAmount(subtotal, currencyCode: fromCurrency)
        }
        return NumberFormattingHelper.formatInputDisplay(inputAmount)
    }
```

- [ ] **Step 4: バリデーションを委譲する**

`allowedInputCharacters` と `isValidInput` を置き換え:

```swift
    private func isValidInput(_ text: String) -> Bool {
        FormulaInputRules.isValidExpression(text)
    }
```

`allowedInputCharacters` の static プロパティは削除する（`FormulaInputRules` 側に規則が移ったため）。

- [ ] **Step 5: 評価を `convert()` に組み込む**

`convert()` の先頭を置き換え。現状:

```swift
    func convert() async {
        let text = inputAmount.trimmingCharacters(in: .whitespaces)
        guard let amount = Double(text), amount > 0 else {
```

を、次に置き換える:

```swift
    func convert() async {
        let text = inputAmount.trimmingCharacters(in: .whitespaces)
        let amountOrNil = await resolveAmount(text)
        guard let amount = amountOrNil, amount > 0 else {
```

`convert()` の下に追加:

```swift
    /// Resolves the input to a number, running the formula pipeline only when
    /// the input actually contains an operator.
    ///
    /// A failure here usually means the expression is unfinished ("120+"), which
    /// is not an error worth showing — the user is mid-keystroke. Division by
    /// zero is the exception: the keypad cannot prevent it, the syntax is valid,
    /// and it only fails at evaluation, so it gets a message.
    private func resolveAmount(_ text: String) async -> Double? {
        formulaSubtotal = nil
        guard !text.isEmpty else { return nil }
        guard FormulaInputRules.containsOperator(text) else { return Double(text) }

        do {
            let value = try await FormulaEvaluator.evaluate(text)
            formulaSubtotal = value
            return value
        } catch FormulaError.divisionByZero {
            errorMessage = FormulaError.divisionByZero.errorDescription
            return nil
        } catch {
            return nil
        }
    }
```

**履歴について（仕様 5.6）**: `convert()` は成功時に `autoSaveToHistory(amount: amount)` を呼ぶ。`amount` は `resolveAmount` が返した**評価後の値**なので、式ではなく数値（`2+3` なら 5）が自動的に記録される。追加の実装は不要だが、上の `testHistoryRecordsTheEvaluatedValueNotTheExpression` でその挙動を固定する。

**エラーの消え方**: `scheduleConversion()` が毎回 `errorMessage = nil` するため、ゼロ除算のメッセージは次のキー入力で自動的に消える。`refreshRate()` は成功時に `errorMessage` を触らないので、`convert()` の early return 後もメッセージは残る。

- [ ] **Step 6: テストが通ることを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests 2>&1 | tail -20
```

期待: `TEST SUCCEEDED`。既存の `ConvertViewModelTests` も全て通ること

- [ ] **Step 7: コミット**

```bash
git add Kanverta/ViewModels/ConvertViewModel.swift KanvertaTests/ViewModels/ConvertViewModelTests.swift
git commit -m "feat: 入力に演算子が含まれるとき数式として評価する"
```

---

### Task 5: 式行の表示とヘルプ修正

**Files:**
- Modify: `Kanverta/Views/Convert/ConvertScreen.swift`（`fromCard`）
- Modify: `Kanverta/Resources/{en,ja,zh-Hans,ko,es,fr,de,pt-BR}.lproj/Localizable.strings`（`help.formula.body`）

**Interfaces:**
- Consumes: Task 4 の `viewModel.formulaExpression`

**⚠️ ヘルプが存在しない機能を約束している**。現在の `help.formula.body`（日本語版）:

> 使える演算子：+ - * / **と括弧**。複数の価格を合計してから換算したい時に便利です。

括弧は今回のスコープ外。このまま出すと使えない機能の説明になる。8言語すべてで括弧への言及を削除し、演算子表記を実際のキー（`÷ × − +`）に合わせる。

- [ ] **Step 1: 式行を `fromCard` に追加する**

`fromCard` の `currencySelector(...)` と大きい `Text(viewModel.formattedInput)` の間に挿入:

```swift
                if let expression = viewModel.formulaExpression {
                    Text(expression)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .transition(.opacity)
                        .accessibilityLabel(String(localized: "accessibility.formulaBar \(expression)"))
                }
```

`accessibility.formulaBar %@` は8言語で既に存在する（日本語は「計算式: %@」）。新規追加は不要。

演算子が無いときはこのブロックが出ないため、**通常利用時の見た目は不変**。

- [ ] **Step 2: `help.formula.body` を8言語で修正する**

`en.lproj`:
```
"help.formula.body" = "You can type a formula instead of a single amount. Entering \"100+50*2\" converts the result automatically.\n\nOperators: + − × ÷. Useful for totalling several prices before converting.";
```

`ja.lproj`:
```
"help.formula.body" = "金額の代わりに数式を入力できます。「100+50×2」と入力すると、計算結果が自動的に換算されます。\n\n使える演算子：+ − × ÷。複数の価格を合計してから換算したい時に便利です。";
```

`zh-Hans.lproj`:
```
"help.formula.body" = "可以输入算式来代替单个金额。输入“100+50×2”后会自动换算计算结果。\n\n可用运算符：+ − × ÷。适合先合计多个价格再换算。";
```

`ko.lproj`:
```
"help.formula.body" = "금액 대신 수식을 입력할 수 있습니다. \"100+50×2\"를 입력하면 계산 결과가 자동으로 환산됩니다.\n\n사용 가능한 연산자: + − × ÷. 여러 가격을 합산한 뒤 환산할 때 편리합니다.";
```

`es.lproj`:
```
"help.formula.body" = "Puedes escribir una fórmula en lugar de un solo importe. Al introducir \"100+50×2\" se convierte el resultado automáticamente.\n\nOperadores: + − × ÷. Útil para sumar varios precios antes de convertir.";
```

`fr.lproj`:
```
"help.formula.body" = "Vous pouvez saisir une formule au lieu d'un montant unique. En tapant « 100+50×2 », le résultat est converti automatiquement.\n\nOpérateurs : + − × ÷. Pratique pour additionner plusieurs prix avant de convertir.";
```

`de.lproj`:
```
"help.formula.body" = "Sie können statt eines einzelnen Betrags eine Formel eingeben. Bei „100+50×2\" wird das Ergebnis automatisch umgerechnet.\n\nOperatoren: + − × ÷. Praktisch, um mehrere Preise zu addieren und dann umzurechnen.";
```

`pt-BR.lproj`:
```
"help.formula.body" = "Você pode digitar uma fórmula em vez de um único valor. Ao inserir \"100+50×2\", o resultado é convertido automaticamente.\n\nOperadores: + − × ÷. Útil para somar vários preços antes de converter.";
```

検証:
```bash
plutil -lint Kanverta/Resources/*.lproj/Localizable.strings
grep -c "括弧\|parenthes\|括号\|괄호\|paréntesis\|parenthè\|Klammer" Kanverta/Resources/*.lproj/Localizable.strings
```

`help.formula.body` に括弧への言及が残っていないこと。

- [ ] **Step 3: テストが通ることを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests 2>&1 | tail -20
```

期待: `TEST SUCCEEDED`

- [ ] **Step 4: シミュレータで動作を目視確認する**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta
xcodebuild -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 16' -configuration Debug build 2>&1 | tail -3
APP=$(find ~/Library/Developer/Xcode/DerivedData -name "Kanverta.app" -path "*Debug-iphonesimulator*" | head -1)
xcrun simctl install "iPhone 16" "$APP"
xcrun simctl launch "iPhone 16" com.kanverta.app
```

確認内容:
1. `120+35+48` と打つ → 式行に `120+35+48`、大きいスロットに `203`、下カードに換算結果
2. `12*3` と打つ → 式行の表示が `12×3`（`*` ではない）
3. `120` だけ打つ → **式行が出ない**（通常利用時の見た目が変わらないこと）
4. `120/0` と打つ → エラーメッセージが出る
5. `120+` の状態 → エラーが出ず、小計も出ない

スクリーンショットを撮り、1と3をレポートに添付する。

- [ ] **Step 5: コミット**

```bash
git add Kanverta/Views/Convert/ConvertScreen.swift Kanverta/Resources
git commit -m "feat: 換算画面に数式の行を表示しヘルプを実装に合わせる"
```

---

## 完了条件

- 404件以上のテストが**すべて通る**（失敗0）
- iPhone SE + accessibility-large でキーパッド4行すべてが表示される（Task 3 Step 6 の実測）
- 演算子を含まない入力では画面の見た目が変わらない（Task 5 Step 4 の目視）
- `help.formula.body` の8言語すべてから括弧への言及が消えている
- `Services/FormulaParser/` に変更が無い（`git diff --stat` で確認）
