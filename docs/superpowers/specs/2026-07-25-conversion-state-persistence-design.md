# 換算状態の永続化 — 設計仕様

**日付**: 2026-07-25
**対象**: Kanverta iOS アプリ
**ステータス**: 設計承認済み・実装待ち

---

## 1. 背景

換算画面を離れて戻る、またはアプリを再起動すると、通貨ペアが毎回 USD → JPY に戻る。
ユーザーが直前に使っていたペアが失われるため、旅行中など同じペアを繰り返し使う場面で毎回選び直す必要がある。

## 2. 根本原因

調査の結果、単なる保存漏れではなく **設定画面と換算画面が接続されていない** ことが判明した。

| # | 事実 | 証拠 |
|---|------|------|
| 1 | 通貨ペアの初期値がハードコード | `ConvertViewModel.swift:17,23` — `var fromCurrency = "USD"` / `var toCurrency = "JPY"` |
| 2 | `UserPreferences.baseCurrency` / `secondaryCurrency` を誰も読んでいない | `SettingsSheet.swift:183,197` が書き込むのみ。読み出し箇所ゼロ |
| 3 | 画面再生成のたびに ViewModel が作り直される | `ConvertScreen.swift:19-33` — `.task` 内で毎回 `ConvertViewModel(modelContainer:)` を生成 |
| 4 | GPS が復元値を上書きする | `ConvertViewModel.swift:229-238` — `hasManuallySelectedCurrency` はインスタンス変数のため起動ごとに `false` に戻る |

**#2 の帰結**: 現状、設定画面で「基準通貨 = EUR」に変更しても換算画面は USD のまま。設定ピッカーは完全に無反応な飾りになっている。

**#4 の帰結**: 単に前回値を復元するだけでは、GPS が即座に上書きして問題が再発する。状態復元と GPS 挙動は同時に設計する必要がある。

## 3. スコープ

### 今回やること

1. 通貨ペアの永続化と復元
2. GPS を「国が変わったとき1回だけ提案」に変更
3. 設定画面の通貨ピッカー2つを削除
4. ~~実機デバッグ用の署名設定（要検証）~~ **未達・次ラウンド送り**（§5.7 参照）。実際に対応したのはアーカイブ（`xcodebuild archive`）が恒久的に失敗する別の不具合で、実機 Debug ビルドの署名は依然として未解決

### 今回やらないこと

- **数式入力（FormulaParser の UI 接続）** — 次ラウンド。エンジンは完成済みだが入口がない
- **レートアラート機能の削除** — 次ラウンド
- **Live Activity の扱い** — 未決。次ラウンドで判断
- `FormulaBarView` / `ContextPresetPills` の接続 — 次ラウンド

## 4. 決定事項

ユーザーとの対話で確定した仕様。

| 論点 | 決定 | 理由 |
|------|------|------|
| 設定ピッカーとの関係 | **ピッカーを削除し、「最後に使ったペア」を唯一の真実にする** | 二重管理を排除。設定を見に行く必要がなくなる |
| 入力金額の復元 | **復元しない（通貨ペアのみ）** | 店頭で次の値札を打つとき、前回の数字を消す手間が発生するため |
| GPS の扱い | **検出国が変わったときに1回だけ提案。勝手に切り替えない** | App Store の訴求ポイント5番目「DETECT — YOUR CURRENCY」を維持しつつ、無断上書きをなくす |

## 5. 設計

### 5.1 状態ストア

UserDefaults を直接参照するとテストが書けないため、プロトコルを1つ切る。

```swift
protocol ConversionStateStoring {
    var lastFromCurrency: String? { get set }
    var lastToCurrency: String? { get set }
    var lastSuggestedCountryCode: String? { get set }
}
```

- **本番実装**: `UserDefaultsConversionStateStore` — App Group (`SharedConstants.appGroupID`) の UserDefaults を使用。キーは `SharedConstants` に追加
- **テスト実装**: メモリ上の辞書を持つ `InMemoryConversionStateStore`

App Group を使う理由は、既に `WidgetDataService` が同じ場所を使っており、保存機構を二重に持たないため。

### 5.2 復元フロー

```
ConvertViewModel.init(modelContainer:store:)
    ↓
store.lastFromCurrency / lastToCurrency が両方存在する？
    ├─ Yes → その値を使う
    └─ No  → 端末の地域から決定（Locale.currencyCode(forRegionCode:)）
             ※ 決定できない場合のみ USD / JPY
```

~~Swift のプロパティオブザーバは `init` 内の代入では発火しないため、復元時に余分な換算リクエストは発生しない。~~

**逸脱3（実装時に反証・`4b81ee5`）**: 上記は誤り。プロパティオブザーバが発火しないのは `init` 本体内の**直接代入**に限られる。`restoreCurrencyPair()` は `init` から呼ばれるメソッドであり、呼ばれる時点で `self` は完全初期化済みのため、その中の `fromCurrency` / `toCurrency` への代入では `didSet` が実際に発火する。実装中にこれを反証し、`isBatchUpdate` フラグでガードする方式（`batchUpdate()` と同じパターン）に切り替えた。余分な換算リクエストが発生しないのは「オブザーバが発火しないから」ではなく「発火はするがガードで抑制しているから」。`ConvertViewModel.swift` の `restoreCurrencyPair()` 直上のコメントと、回帰テスト `testRestorationDoesNotWipeInitialRate`（`ConvertViewModelTests.swift`）がこれを裏付ける。

**2つのイニシャライザの扱い**: `ConvertViewModel` には `init(modelContainer:)`（本番）と `init(service:)`（テスト用シーム）がある。

- 両方に `store: ConversionStateStoring` 引数を追加する
- 本番用はデフォルト引数で `UserDefaultsConversionStateStore()` を使う
- テスト用は呼び出し側が明示的に注入する

片方だけに復元処理を入れると挙動が食い違うため、**共通の private ヘルパー `restoreCurrencyPair(from:)` を両 init から呼ぶ**。

### 5.3 保存タイミング

**単純に `didSet` へ入れてはいけない。** `swapCurrencies()`（`ConvertViewModel.swift:194-217`）は `isBatchUpdate = true` の中で `fromCurrency` → `toCurrency` の順に代入するため、`didSet` で無条件保存すると:

1. `fromCurrency = prevTo` の直後に保存 → ストアの状態が **`(prevTo, prevTo)` という同一通貨ペア**になる
2. `toCurrency = prevFrom` の後に再度保存 → 正しい値に戻る

この 1 と 2 の間にアプリが強制終了すると、次回起動時に同一通貨ペアが復元される。`convert()` は同一通貨を恒等変換（レート 1.0）として扱うため、ユーザーには「なぜか同じ通貨同士になっている」状態で復帰する。

**対策**: 無条件保存はせず、**ペアが確定した時点で1回だけ保存する**。

- 非バッチ経路: `didSet` 内、既存の `isBatchUpdate` ガードを通過した後に保存
- バッチ経路: `batchUpdate()` と `swapCurrencies()` の末尾（`isBatchUpdate = false` の後）で保存

これにより中間状態が永続化されることはない。

### 5.4 GPS 提案

`applyGPSDetectedCurrency` から上書きロジックを撤去し、提案の発火判定に置き換える。

**発火条件（すべて満たすとき）**:
- 検出国コード ≠ `store.lastSuggestedCountryCode`
- 検出通貨 ≠ 現在の `toCurrency`
- 検出通貨 ≠ 現在の `fromCurrency`

最後の条件は実装時に追加。これが無いと、例えば `JPY → USD` で使用中に日本を検出したとき提案が出てしまい、承諾すると `JPY → JPY` という同一通貨ペアになる。さらに `persistCurrencyPair()` の `from != to` ガードに弾かれて保存も黙って失敗する。

**提案 UI**: 既存の `offlineBanner`（`ConvertScreen.swift:458-484`）と同じスタイルの一時バナー。条件付き表示のため常駐せず、画面の過密を悪化させない。

**確定動作**: 「切り替える」「閉じる」どちらを選んでも `store.lastSuggestedCountryCode` を検出国で更新する。同じ国にいる限り再表示されない。

**削除するもの**: `hasManuallySelectedCurrency` フラグと `markManualCurrencySelection()`。書き込み元は 2 つのピッカーシート、読み出し元は `applyGPSDetectedCurrency` のみで、いずれも本設計で書き換わるため不要になる。

**検出のタイミング（重要）**: `LocationService` は `locationManager.requestLocation()` によるワンショット取得であり、位置を常時監視していない（`LocationService.swift:61-65`）。検出は `ConvertScreen.task` が `requestLocationDetection()` を呼ぶとき、すなわち **ConvertScreen が生成されるタイミング（実質アプリ起動時）** に1回だけ走る。

したがって「国が変わったら提案」の実際の粒度は **アプリ起動単位**である。アプリを起動したまま国境を越えても再検出はされない。着陸後にアプリを開く、という想定ユースケースは満たすため、**`LocationService` 自体への変更は不要**。

**既知のトレードオフ**: 記録するのは直近1国のみのため、A国 → B国 → A国 と往復すると A 国で再度提案が出る。実害が小さいため許容する。

### 5.5 設定画面

`SettingsSheet.currencySection`（`SettingsSheet.swift:181-212`）を削除する。

**ローカライズキーの扱い**: `settings.baseCurrency` / `settings.secondaryCurrency` / `settings.currency` が 8 言語すべてで未使用になる。**これらは削除する**（実装中に再発見して迷わないよう明記）。

### 5.6 UserPreferences のフィールド

`baseCurrency` / `secondaryCurrency` は **削除しない**。

`SchemaVersions.swift` の `SchemaV1` は既に App Store 配信済みで、`KanvertaMigrationPlan.stages` は空配列。フィールド削除には SchemaV2 とマイグレーションステージの追加が必要になり、リスクが利益を上回る。

**本設計適用後、この2フィールドは読み手も書き手も存在しない完全な死にフィールドになる。** その旨をコード上のコメントに明記し、将来 SchemaV2 を作る際の削除候補として残す。

### 5.7 署名設定 — ⚠️ 未達・次ラウンド送り

**実施結果（`447860c`）**: 本ラウンドで実際に修正したのは、`xcodegen generate` がターゲットレベルに既定で `iPhone Developer` を出力し、それが `settings.base` の指定より優先されて**アーカイブ（`xcodebuild archive`）が恒久的に失敗する**不具合。これは下記の実機デバッグ署名の問題とは別物で、案A/案Bのどちらでもない対処だった（詳細: `.superpowers/sdd/final-review.md` Strength 10）。

**したがって実機デバッグ用の署名設定は未達のまま。** 生成後の `Kanverta.xcodeproj/project.pbxproj` は今も4ターゲット全てで `ProvisioningStyle = Manual`、`CODE_SIGN_IDENTITY = "Apple Distribution"`（Debug/Release 両方）。実機 Debug ビルドは引き続き配布証明書を要求する。

**残件（次ラウンド）**:
1. チーム `N9DQ8RB7VC` の Apple Development 証明書を取得する。作業機のキーチェーンには `5RM67VA8HL` チームの Apple Development 証明書はあるが、`N9DQ8RB7VC`（本プロジェクトの `DEVELOPMENT_TEAM`）のものは無い（`security find-identity -v -p codesigning` で確認済み）
2. 実機（`ぼくのiPhone`, UDID `00008110-000604EC36BA401E`）でデベロッパモードを有効化する
3. 上記2点を満たした上で、下記の案A/案Bのいずれかを選び `xcodegen generate` → 実機ビルドで検証する

実機デバッグには開発用署名が必要だが、現行は配布用固定になっている。

```yaml
project.yml:26-30
settings:
  base:
    DEVELOPMENT_TEAM: "N9DQ8RB7VC"
    CODE_SIGN_STYLE: Manual
    CODE_SIGN_IDENTITY: "Apple Distribution"
```

**検証済みの事実**（XcodeGen 2.44.1 で実測）:

| 記述位置 | `ProvisioningStyle`(TargetAttributes) | buildSettings |
|---|---|---|
| `settings.base`（プロジェクトレベル） | ✅ 出力される | ✅ |
| `configs:` 配下（per-config） | ❌ **出力されない** | ✅ のみ |

現行の `Kanverta.xcodeproj/project.pbxproj` は 4 ターゲット全てに `ProvisioningStyle = Manual` を持つ（742, 746, 751, 755 行）。per-config に移すとこれが消えるため、**「Release の挙動は変わらない」とは断言できない**。

**候補案**:

- **案A: プロジェクト全体を Automatic 署名にする** — 最も確実で標準的。Xcode が Debug に Development、Release に Distribution を自動選択する。ただし配布ビルドの署名経路が現行と変わる
- **案B: base は Manual のまま、Debug に `CODE_SIGN_IDENTITY[sdk=iphoneos*] = "Apple Development"` と開発用プロファイルを指定** — Release は完全に不変。ただし開発用プロビジョニングプロファイルの用意が必要

**実装時の必須手順**: どちらを採るにせよ、変更後に `xcodegen generate` を実行し、生成された `project.pbxproj` の `ProvisioningStyle` と `CODE_SIGN_IDENTITY` を確認してから実機ビルドを試す。机上で決めない。

**前提条件（未充足）**: `ぼくのiPhone (18.7.8)` は現在オフラインで、UDID `00008110-000604EC36BA401E` が Developer Portal に登録済みかは未確認。Automatic 署名は端末登録を必要とするため、**初回は実機を Mac に接続して信頼させる操作が要る**。これは実装作業では完了できない前提条件。

## 6. テスト計画

新規テストは `KanvertaTests/ViewModels/` に追加し、`InMemoryConversionStateStore` を注入して実施する。

| 対象 | 検証内容 |
|------|---------|
| 復元 | 保存済みペアがある場合、その値で初期化される |
| フォールバック | 保存が空の場合、端末の地域から通貨が決まる |
| 保存（非バッチ） | ピッカーでの変更が保存される |
| 保存（バッチ） | `batchUpdate()` 経由の変更が保存される |
| 中間状態 | `swapCurrencies()` の途中で同一通貨ペアが保存されない |
| GPS 提案 | 同じ国では2回目の提案が発火しない |
| GPS 提案 | 国が変わったら再び1回発火する |
| GPS 提案 | 検出通貨が現在の `toCurrency` と同じなら発火しない |
| 回帰 | 既存 387 件が引き続き通る |

## 7. 影響範囲

| ファイル | 変更内容 |
|---------|---------|
| `ConvertViewModel.swift` | 復元・保存・GPS 提案判定。`hasManuallySelectedCurrency` 削除 |
| `ConvertScreen.swift` | 提案バナー追加。`markManualCurrencySelection()` 呼び出し削除 |
| `SettingsSheet.swift` | `currencySection` 削除 |
| `LocationService.swift` | **変更なし**（既存のワンショット検出で足りる。5.4 参照） |
| `SharedConstants.swift` | 状態ストア用キー追加 |
| 新規ファイル | `ConversionStateStore.swift`（プロトコル + UserDefaults 実装） |
| `UserPreferences.swift` | 死にフィールドである旨のコメント追加 |
| `Localizable.strings` × 8 | 提案バナー文言を追加、未使用キー3件を削除 |
| `project.yml` | ~~署名設定（案A / 案B は実装時に検証して決定）~~ **未達**。本ラウンドで直したのはアーカイブ失敗のみ（§5.7 参照） |

## 8. 未解決事項

1. **実機デバッグ用の署名方式（案A / 案B）— 未達、次ラウンド送り** — チーム `N9DQ8RB7VC` の Apple Development 証明書が作業機に無い（`5RM67VA8HL` のものはある）。取得後、実機のデベロッパモード有効化と合わせて `xcodegen generate` の出力を確認して決定する（§5.7 参照）
2. **実機の Developer Portal 登録状況** — 端末接続時に判明する
3. **Live Activity 機能の存続** — 次ラウンドで判断
