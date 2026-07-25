# 数式入力 — 設計仕様

**日付**: 2026-07-25
**対象**: Kanverta iOS アプリ
**ステータス**: 設計承認済み・実装計画待ち

---

## 1. 背景

`Services/FormulaParser/` に完成した数式エンジンがある。

| | 規模 |
|---|---|
| 実装（Tokenizer / Parser / Evaluator / FormulaModels） | 460行 |
| テスト | 892行・**85件、全て通過中** |

四則演算の優先順位、括弧のネスト、単位混在の評価、14種のエラー型、入力長・ネスト深度・トークン数・桁数の上限バリデーションまで実装されている。

**しかしユーザーはこの機能に到達できない。** `NumberPadView` のキーは `1〜9` `0` `.` `⌫` の12個で、**演算子キーが1つも無い**。`+` を打つ手段が存在しないため、エンジンは一度も実行されない。

さらに、ヘルプ画面には `help.formula.title` / `help.formula.body` として**数式入力の説明が8言語で入っている**。存在しない機能の説明を読んだユーザーは、使えない機能を探すことになる。

## 2. スコープ

### 対応する

- **同一通貨の加算・減算**: `120 + 35 + 48`（ホテル・電車・夕飯の合計）
- **乗算・除算**: `12 × 3`（個数）、`120 ÷ 4`（割り勘）

通貨はピッカーで選んだ `fromCurrency` / `toCurrency` をそのまま使う。

### 対応しない

- **括弧** — キーが2つ増えてテンキーが混み合う。エンジンは対応済みなので、必要になれば後から足せる
- **通貨混在**（`120EUR + 30USD`）— 入力に通貨コード（英字）が必要になり、テンキーへの英字入力という別問題が発生する。エンジンは対応済み

## 3. この設計で判明した簡略化

**`ConversionProvider` の実装は不要。**

通貨をピッカー固定にしたことで、式の中に単位が現れない。`Evaluator.evaluate` は `detectTargetUnit` が nil を返すと「Pure arithmetic」の経路に入り（`Evaluator.swift:21-30`）、`provider.convert` を**一度も呼ばない**。

したがって `CurrencyService` とのアダプタを書く必要はなく、既存テストが使っている `NoOpProvider` と同じもので足りる。

```
"120+35+48" → Tokenizer → Parser → Evaluator(NoOpProvider) → 203
                                                              ↓
                                        既存の convert() が 203 EUR → JPY
```

既存の85件のテストは、まさにこの純粋算術の経路を検証している。新しい経路を作るのではなく、完成済みのものに入口を付ける作業になる。

## 4. 決定事項

ユーザーとの対話で確定した仕様。

| 論点 | 決定 | 理由 |
|------|------|------|
| 演算子の配置 | **4列目に縦並び**（`÷ × − +`） | **キーパッドの高さが増えない。** 直前に修正したレイアウト制約（大きい文字でテンキーが画面外に出る問題）を維持できる。iOS 電卓と同じ配置 |
| 表示 | **上カードに「式（小）＋小計（大）」、下カードに換算結果** | 「203ユーロで32,340円」と両方の通貨で合計が見える。式を打つ動機が「合計を知りたい」ことなので目的に合う |
| 不正入力 | **キーパッド側で防ぐ** | 式が「正しい」か「入力途中」のどちらかにしかならなくなり、エラー表示という概念がほぼ不要になる |

## 5. 設計

### 5.1 キーパッド

3列 → 4列。`NumberPadView` の `NumberKey` に演算子を追加する。

```
1  2  3  ÷
4  5  6  ×
7  8  9  −
.  0  ⌫  +
```

演算子は `FormulaModels.swift` の既存 `Operator` enum を使う。`Operator.rawValue` は `+ - * /` で、これが Tokenizer の受け取る形式。**表示は `÷ × −` に読み替える**（`/ * -` をそのまま出さない）。

**ボタン幅**: iPhone SE (375pt) で 99pt → 72pt に細くなる。Apple の最小タップ領域 44pt は上回る。

### 5.2 入力規則

`NumberPadView.handleTap` が文字列を直接操作している現状を、**UI を通さずテストできる純粋関数**に切り出す。

```swift
enum FormulaInputRules {
    /// キー入力を現在の文字列に適用する。不正になる入力は無視または置換する。
    static func apply(_ key: NumberKey, to text: String) -> String

    /// 演算子を含むか（式か、ただの数字か）
    static func containsOperator(_ text: String) -> Bool
}
```

**規則**:

| 状況 | 挙動 |
|---|---|
| 先頭で演算子 | 無視 |
| 演算子の直後に演算子 | **置換**（`120+` に `×` → `120×`）。打ち間違いの訂正が自然にできる |
| 同一数値内の2つ目の `.` | 無視 |
| 演算子の直後に `.` | `0.` を挿入（既存の先頭 `.` と同じ扱い） |
| `⌫` | 1文字削除。長押しで全消去（既存どおり） |

これにより式は常に「正しい」か「入力途中」のどちらかになり、**壊れた式が存在しなくなる**。

**`NumberKey` の可視性**: 現在 `NumberPadView.swift:51` で `private enum NumberKey` として宣言されている。`FormulaInputRules` が引数に取るため、`private` を外して internal にする（またはキー定義ごと `FormulaInputRules.swift` へ移す）。実装時にどちらかを選ぶこと。

### 5.3 バリデーションの変更 — ⚠️ 既存ロジックの前提が崩れる

`ConvertViewModel.isValidInput`（`:249-256`）は現在:

```swift
private static let allowedInputCharacters = CharacterSet(charactersIn: "0123456789.")
...
let dotCount = text.filter { $0 == "." }.count
if dotCount > 1 { return false }
```

**2箇所とも変更が必要**:

1. 許可文字に `+ - * /` を追加する
2. **小数点の判定を「文字列全体で1個」から「数値ごとに1個」に変える。** `1.5 + 2.5` は小数点が2個あるが正当な式である。現状のままだと弾かれる

判定は `FormulaInputRules` 側に寄せ、`isValidInput` はそれを呼ぶ形にする。ロジックが2箇所に分かれないようにする。

### 5.4 評価

`ConvertViewModel` に評価経路を足す。

```
inputAmount に演算子が含まれるか？
├─ No  → 今までどおり Double(inputAmount)
└─ Yes → Tokenizer → Parser → Evaluator(NoOpProvider) → 小計
             ↓ 失敗
          小計なし（表示は変えない）
```

小計が得られたら、**それを既存の換算経路に流す**。`convert()` の本体は変更しない。

**エラー表示**: 入力規則で防げない失敗は実質**ゼロ除算のみ**（`120 ÷ 0` は打てて構文も正しく、評価時に `FormulaError.divisionByZero` になる）。このときだけ `errorMessage` に出す。`error.formula` のローカライズは8言語で既に存在する。

**入力途中（`120+` など）はエラーではない。** 何も表示せず、小計も出さない。数字を打ち終えた時点で小計が現れる。

### 5.5 表示

`ConvertScreen` の `fromCard` に条件付きの式行を追加する。

```
🇪🇺 EUR
   120+35+48        ← .caption.monospaced()、演算子があるときだけ
              203   ← 既存の 56pt スロット（小計）
```

**演算子が無いときは行が出ない。** 通常利用時の見た目は完全に不変。

**`formatInputDisplay` の扱い**: 現在 56pt スロットは `NumberFormattingHelper.formatInputDisplay(inputAmount)` を表示している。この関数は `Double(text)` に失敗すると入力をそのまま返すので、式を渡しても壊れないが表示が生の文字列になる。**式のときは小計（Double）を渡す**こと。

### 5.6 履歴

保存するのは**評価後の数値**（203）。式そのものは保存しない。履歴から復元しても式は編集できないため、値のほうが素直。`ConversionHistory` のスキーマ変更は不要。

### 5.7 ヘルプ — ⚠️ 現状の文言が括弧を約束している

`help.formula.body` は8言語で既に存在するが、内容が今回のスコープと食い違う。日本語版:

> 使える演算子：+ - * / **と括弧**。複数の価格を合計してから換算したい時に便利です。

**括弧は今回のスコープ外**なので、このまま出すと存在しない機能を説明することになる。今日すでに `help.gps.body` が実装と矛盾していた問題（GPS の自動切替を説明したまま挙動を変えていた）を修正しているので、同じものを新たに作らない。

**8言語すべてで括弧への言及を削除する。** あわせて、演算子の表記を実際のキー（`÷ × − +`）に合わせるかも検討する（現状は `+ - * /` と内部表現で書かれている）。

## 6. テスト計画

| 対象 | 内容 |
|------|------|
| `FormulaInputRules` | 先頭演算子の無視、演算子の置換、小数点の重複、演算子直後の小数点、削除 |
| `isValidInput` | `1.5+2.5` が通ること（現状は弾かれる） |
| `ConvertViewModel` | 式入力で小計が出る／ゼロ除算で `errorMessage`／入力途中は無音／小計が換算に流れる |
| 既存85件 | パーサ本体。変更なしで通り続けること |

## 7. 影響範囲

| ファイル | 変更内容 |
|---------|---------|
| `Views/Shared/NumberPadView.swift` | 4列化、演算子キー、`FormulaInputRules` の利用 |
| 新規 `Utilities/FormulaInputRules.swift` | 入力規則の純粋関数 |
| `ViewModels/ConvertViewModel.swift` | 評価経路、`isValidInput` の変更、小計の保持 |
| `Views/Convert/ConvertScreen.swift` | `fromCard` の式行 |
| `Resources/*.lproj` × 8 | 演算子キーのアクセシビリティラベル、`help.formula.body` の確認 |
| 新規テスト | `FormulaInputRulesTests`、`ConvertViewModelTests` への追加 |

**`Services/FormulaParser/` は変更しない。**

## 8. 未解決事項

なし。括弧と通貨混在は意図的にスコープ外とし、必要になった時点で別途設計する。
