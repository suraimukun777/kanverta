# カメラで読んだ金額: 小数のない通貨の桁区切りと入力欄の書き方 — 設計

**日付**: 2026-11-30
**規模**: 小さな変更（短い設計。会話でユーザーが承認済み）
**ブランチ**: `feature/ocr-zero-decimal-amounts`

## 何のためか

1. **円の値札 `¥1.234` が 1.234円として入る。** `NumberFormattingHelper.parseNumber` は、区切りが1つだけの数字を文字だけでは判断できず、ドットを常に小数点とみなしている。小数のない通貨なら、区切りは必ず桁区切りと決められる（BACKLOG P3-8、ユーザー本人の提案の第一段階）。
2. **カメラで読んだ金額が `1234.00` のように小数2桁付きで入力欄に入る。** `ConvertScreen` のカメラのコールバックが `String(format: "%.2f", value)` で書いているため。円では不自然で、ビットコインでは小さい値が消える。

## 決まったこと

### 1. 小数のない通貨では、区切り1つ＋後ろちょうど3桁を桁区切りとみなす

- `parseNumber(_ string: String, currencyCode: String? = nil) -> Double?` に通貨コードを渡せるようにする。既定値 `nil` のときは今と同じ動き。
- 対象は `AppConstants.Currency.zeroDecimalCurrencies`（21通貨）だけ。
- 区切り（`.` または `,`）が1つだけで、その後ろがちょうど3桁のときに桁区切りとみなす: `1.234` → 1234、`12.345` → 12345。
- 3桁でないもの（`1.5`、`1.23`）は今の読み方のまま。無理に読み替えると別の誤りを生むため。
- 区切りが2回以上、または `.` と `,` が両方ある場合は、今のロジックのまま（すでに正しく読める）。
- 小数のある通貨（USD、EUR など）の読み方は一切変えない。既存テスト `testParseNumberAmbiguousSingleDotKeepsCurrentBehavior` などはそのまま残す。
- 使う通貨は、カメラ画面で選んでいる変換元の通貨（`CameraFullScreenView.fromCurrency`）。

### 2. カメラで読んだ金額を入力欄に書くときの形

- 「=」の答えの書き戻しと同じ規則を使う。小数のない通貨は0桁、暗号通貨・貴金属は8桁、それ以外は2桁で丸め、末尾の0と小数点を落とす。
- `NumberFormattingHelper.formatCommittedFormulaValue` は用途が広がるので `formatAmountForInput(_:currencyCode:)` に名前を変える。
- カメラのコールバックの処理は `ConvertViewModel.applyScannedValue(_ value: Double, from: String, to: String)` に移し、テストできるようにする。

## やらないこと

- レシートの日付（`31.12.2024`）を金額として読む問題（ユーザーが今回は見送りと判断）
- 小数のある通貨の区切りの判断（ドル・ポンドの表、ユーロの国別の違い）
