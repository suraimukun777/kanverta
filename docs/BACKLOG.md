# Kanverta 残作業

**作成**: 2026-07-25（換算状態の永続化をマージした時点）
**基準コミット**: `4c0a1c1`
**テスト**: 416件 0失敗

優先度は「ユーザーへの実害」で並べている。レビュー由来の指摘は下位だが、これは重要でないという意味ではなく、実害が確認できていないという意味。

---

## P1 — ユーザーに実害があり、今も起きている

### 1. 大きい文字サイズでテンキーが使えない

`Kanverta/Views/Shared/NumberPadView.swift`

Dynamic Type を `accessibility-large` にすると、`NumberPadView` が可視領域を **224.5pt** はみ出す。最下段（`0` / `.` / `⌫`）に触れない。**GPS 提案バナーの有無に関係なく発生する**（バナー由来の押し出しは対応済み）。

視覚補助を使っているユーザーは、以前からアプリの主要な入力手段を使えていない。iPhone SE (3rd gen) のシミュレータで実測済み。

原因は `GeometryReader` 内の `VStack` に `ScrollView` が無く、`NumberPadView` の高さが `@ScaledMetric` で伸びる一方、柔軟な要素が `Spacer(minLength: 0)` しか無いこと。

対応案: キーボード領域をスクロール可能にする、文字サイズ上限を設ける、あるいはレイアウトを再設計する。**アクセシビリティ対応は App Store のガイドライン上も要求される**ので、優先度は高い。

### 2. ヘルプが存在しない機能を説明している

`Kanverta/Resources/*.lproj/Localizable.strings` の `help.formula.title` / `help.formula.body`

ヘルプ画面に「数式入力」の説明があるが、**その機能に到達する手段がアプリに存在しない**（下記 P2-3 参照）。8言語すべてに説明文が入っている。

読んだユーザーは使えない機能を探すことになる。P2-3 を実装するか、実装しないならヘルプから削除するか、どちらかで解消する。

---

## P2 — 最初の相談で挙がったまま未着手

2026-07-25 の会話で「使いやすくしたい」という文脈で挙がった項目。今回のスコープ（状態の永続化）には含めなかった。

### 3. 数式入力（FormulaParser の UI 接続）— ★本人が「ほしい」と明言

**エンジンは完成している**が、入口が無い。

| | 規模 |
|---|---|
| 実装（Tokenizer / Parser / Evaluator / Models） | 460行 |
| テスト | 892行・**85件（全て通過中）** |

できること:
- 四則演算 `+ - * /` の優先順位、括弧のネスト
- **単位混在の式**: `120EUR + 35EUR + 48EUR` を JPY で評価（`ConversionProvider` 経由で実レートを引く）
- `breakdown` 配列に変換過程を記録 → 内訳表示が作れる
- エラー14種、うち4種は8言語でメッセージ済み

**到達できない理由**: `NumberPadView` のキーが `1〜9` `0` `.` `⌫` の12個だけで、**演算子キーが1つも無い**。ユーザーは `+` を打つ手段を持たない。

想定ユースケース: 「ホテル120EUR + 電車35EUR + 夕飯48EUR は日本円でいくら?」を一発で出す。現状は3回換算して手元で足し算するしかない。

**注意**: P1-1（テンキーがはみ出す）と同じ画面を触る。演算子キーを足すとキーパッドがさらに高くなるので、**先に P1-1 を解決すべき**。

### 4. `FormulaBarView` / `ContextPresetPills` の接続

`Kanverta/Views/Convert/ConvertScreen.swift:576, 589`

どちらも**実装済みで、`body` から呼ばれていない**。定義だけが残っている。

- `FormulaBarView` — `100 × 149.5 = 14,950` の計算式表示。`accessibility.formulaBar` は8言語入り済み
- `ContextPresetPills` — 金額のクイック入力ピル。通貨によって内容が変わる（JPY等なら `100/1,000/5,000/10K/50K`、他は `1/10/50/100/500/1,000`）

`body` に1行足せば出るが、**画面が既に過密**なので置き場所の設計が要る。P1-1 と併せて検討するのが妥当。

### 5. レートアラート機能の削除 — ★本人が「いらない」と明言

| ファイル | 行数 |
|---|---|
| `Views/Convert/RateAlertSheet.swift` | 242 |
| `Services/RateAlertService.swift` | 101 |
| `Models/RateAlert.swift` | 39 |

他に `KanvertaApp.swift`（バックグラウンドタスク登録）、`AppDelegate.swift`（通知処理）、`ConvertScreen.swift`（ボタン）、テスト3ファイルが参照。

**⚠️ スキーマ制約**: `RateAlert` は `SchemaVersions.swift` の `SchemaV1` に含まれており、`SchemaV1` は App Store 配信済み。`KanvertaMigrationPlan.stages` は空配列。**モデルの削除には SchemaV2 とマイグレーションステージの追加が必要**。`UserPreferences.baseCurrency` と同じ制約。

現実的な進め方: まず UI とサービスを削除して機能を落とし、モデルは死にフィールドとして残す。SchemaV2 を作る機会にまとめて削除する。

削除する場合、ヘルプの `help.alerts.*`（8言語）も併せて削除すること。

### 6. Live Activity の存続判断

| ファイル | 行数 |
|---|---|
| `Services/LiveActivityService.swift` | 70 |
| `Shared/RateTrackingActivity.swift` | 38 |
| `KanvertaWidgets/LiveActivityView.swift` | 101 |

ロック画面と Dynamic Island にレートを常駐表示する機能。換算画面の「ライブ」ボタンで開始する。

会話の時点で**本人が機能の存在を認識していなかった**（「ライブ機能ってなんやったっけ?」）。使っていないなら削除候補だが、アラートと違って明確な「いらない」表明は出ていない。**まず判断が必要。**

---

## P3 — レビュー由来（実害未確認）

4次にわたるレビューで挙がり、非ブロッキングと判定されたもの。詳細は `.superpowers/sdd/final-review*.md`（gitignore 対象、ローカルのみ）。

### 7. `parseNumber` が日付をタップすると金額として入る

`Kanverta/Utilities/NumberFormattingHelper.swift`

`31.12.2024`（欧州式の日付）→ `31122024`。カメラでレシートの日付をタップすると金額欄に入る。

ただし `2024-12-31` 形式は**この変更以前から**同じ挙動（ハイフンが除去されて `20241231`）だったので、新規の壊れ方ではない。数値が入力欄に見える形で入るのでユーザーは気づける。

硬化策: 最終グループが3桁・それ以外が2桁または3桁であることを要求する（インド式 `12,34,567` は通り、`31.12.2024` と `1,2,3` は落ちる）。

### 8. 通貨情報を使った数値解析の曖昧さ解消 — ★本人の提案

単一区切りのケース（`1.234` / `1,23`）は文字列だけでは米国式か欧州式か判別できず、現状は一貫して米国式に倒している。

`fromCurrency` を使えば解ける場合がある:

- **zero-decimal 通貨**（`SharedConstants.zeroDecimalCurrencies` の21通貨）なら小数点はありえないので、区切りは必ず桁区切りと**論理的に確定できる**。ここが一番確実
- USD / GBP / CHF などは慣習が一意なので表を作れば解ける
- **EUR は国によって真逆**（独仏 `1.234,56` / 愛 `1,234.56`）なので通貨コードだけでは解けない

**⚠️ 間違えたときの壊れ方が「無言で1000倍」**（`¥1.234` → `¥1,234`）で、無反応バグより検知しにくく実害も大きい。設計を切ってテストを書いてから入れること。

### 9. その他の Minor

- `AppError.invalidConversion` / `.apiError` がローカライズ済みテンプレートに生の英語を混ぜる（例: ja で「変換エラー: No rate for USD → XAU」）
- 仕様書 §5.1 が旧2キー方式のプロトコル定義のまま
- `regionFallbackPair()` の出力が `currencyByCode` に対して未検証
- `convert()` の `defer { isLoading = false }` が無条件（現行のデバウンス値では踏めないが、踏めない理由が別の場所の定数に依存）
- 追い越しテストの `while` に上限が無く、退行時にアサーション失敗ではなく XCTest タイムアウトまでハングする
- `testPairChangeDuringInFlightRefreshRateDoesNotAssignStaleResult` が `Task.sleep(30ms)` のまま（姉妹テストは `Gate` で決定的）

---

## P4 — インフラ・リポジトリ衛生

### 10. ビルド成果物が git 管理下

`build/` 配下に **379ファイル・43MB** が追跡されている（`.xcarchive`、dSYM 等）。

対応: `.gitignore` に追加して `git rm -r --cached build`。履歴からも消すなら別途 filter-repo が要る。

### 11. 実機への直接インストールができない

2つの前提が未充足:

1. **チーム `N9DQ8RB7VC` の Apple Development 証明書が無い。** 作業機のキーチェーンにあるのは `5RM67VA8HL` チームのもの（`security find-identity -v -p codesigning` で確認済み）
2. **iPhone のデベロッパモードが未有効**（設定 → プライバシーとセキュリティ → デベロッパモード → ON → 再起動）

どちらも Xcode の GUI と Apple ID が要る作業。**アーカイブは通るので TestFlight 経由なら実機に入れられる。**

---

## ⚠️ 触る前に読むこと

### `CurrencyService` のキャッシュ戦略を変更する場合

`ConvertViewModel.refreshRate()` の「追い越された呼び出しが破壊的な書き込みをしない」という保証は、**ViewModel 側のガードではなく `CurrencyService` のフォールバックが無条件であることに載っている**:

- `fetchExpiredCache` — 有効期限の述語なし、到達性のゲートなし
- `fetchCoinGeckoCachedRate` — 同じく無条件
- 両者とも throw の**前**に引かれる

後発が成功した＝そのベースの行が DB にある → 先発は必ずヒットして成功で返る → `catch` に入らない → 破壊的な書き込みが起きない、という論理。

**ここに「オフラインのときだけ期限切れキャッシュを使う」というもっともらしいゲートを足した瞬間、修正済みの不具合が同一ペア経路で復活する。** この依存はコードにもテストにもコメントにも書かれていない。

### 世代カウンタは入れないこと

`isCurrentPair` は同一ペアの2つの同時飛行を区別できないが、世代カウンタで固めると**逆順ケース**（後発が失敗し先発が後から成功）で画面が現状より悪化する。4次レビューが3次レビューの提案に反論した結果として、現状維持が正しい。
