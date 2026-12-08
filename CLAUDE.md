# Kanverta - CLAUDE.md

## プロジェクト概要

Kanvertaは通貨換算iOSアプリ（下のタブは「換算」と「両替チェック」の2つ）。主な機能:

- 160+通貨のリアルタイム為替レート変換（ExchangeRate-API / Frankfurter API デュアル構成）
- 暗号通貨対応（BTC, ETH, BNB, XRP, SOL等 10種 — CoinGecko API）
- 貴金属対応（金 XAU / 銀 XAG — CoinGecko API）
- OCRカメラスキャン（価格タグ・看板から金額を読み取り即時変換）
- GPS通貨自動検出（CoreLocation で現在地の通貨を自動選択）
- お気に入り通貨ペア、変換履歴
- 数式入力（÷×−+ と「=」で確定してから換算）
- 両替チェック（両替所の看板のレートを入れると、手数料込みで市場レートより何%不利かを計算し、良い <3% / 普通 3–7% / 高い ≥7% で判定。受け取り額と損する金額も表示）
- レートチャート（1W/1M/3M/1Y/2Y/5Yの履歴グラフ表示）
- WidgetKit対応（クイック換算・レート推移・ロック画面。ウィジェット自身が1時間ごとにレートを取得し、タップでそのペアの換算画面を開く `kanverta://convert?from=&to=`）
- 広告表示（Google AdMob）、広告除去課金（StoreKit 2）
- スプラッシュスクリーン（アプリロゴ + アニメーション、ダークモード対応）
- ヘルプ画面（10セクションの使い方ガイド、全8言語対応）
- SwiftData VersionedSchema / SchemaMigrationPlan 対応

## 技術スタック

- **UI**: SwiftUI
- **データ永続化**: SwiftData（iOS 17+）
- **ウィジェット**: WidgetKit
- **為替レートAPI**: ExchangeRate-API (primary) / Frankfurter (fallback)
- **暗号通貨・貴金属API**: CoinGecko
- **GPS検出**: CoreLocation / CLGeocoder
- **広告**: Google Mobile Ads SDK（SPM経由）
- **課金**: StoreKit 2
- **OCR**: Vision フレームワーク
- **ログ**: OSLog（`Logger` extension）
- **最小デプロイターゲット**: iOS 17.0
- **Swift バージョン**: 5.9

## ビルドシステム

XcodeGen を使用。`project.yml` からXcodeプロジェクトを生成する。

```bash
# プロジェクト生成
xcodegen generate

# ビルド
xcodebuild -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator build

# テスト
xcodebuild -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' test
```

## ディレクトリ構造

```
Kanverta/
├── project.yml                  # XcodeGen 定義ファイル
├── Kanverta/                    # メインアプリターゲット
│   ├── App/                     # アプリエントリーポイント（KanvertaApp, ContentView, MainTabView）
│   ├── Models/                  # SwiftData @Model（UserPreferences, FavoriteConversion, ConversionHistory, CachedExchangeRate, UsageFrequency, SchemaVersions。RateAlert は削除済み機能のスキーマ互換のためだけに残る）
│   ├── ViewModels/              # @Observable ViewModel（ConvertViewModel, ExchangeCheckViewModel）
│   ├── Views/
│   │   ├── Convert/             # 通貨変換画面（ConvertScreen, CurrencyPicker, Chart, Alert等）
│   │   ├── Shared/              # 共通UIコンポーネント（GlassCard, NumberPad, BannerAdView, HelpView, SplashScreen等）
│   │   ├── Camera/              # OCRカメラ画面（CameraFullScreenView, OCROverlay）
│   │   ├── ExchangeCheck/       # 両替チェック画面（ExchangeCheckScreen）
│   │   └── Onboarding/         # オンボーディング画面
│   ├── Services/                # ビジネスロジック
│   │   ├── CurrencyService.swift        # デュアルAPI通信（ExchangeRate-API + Frankfurter）+ CoinGecko（暗号通貨・貴金属）
│   │   ├── HistoricalRateService.swift  # 過去レート取得・5Yチャート対応（URLSession.shared使用）
│   │   ├── LocationService.swift        # CoreLocation GPS通貨自動検出
│   │   ├── StoreManager.swift           # StoreKit 2 課金管理（エラーリカバリ・リトライ対応）
│   │   ├── AdManager.swift              # 広告表示管理
│   │   ├── OCRService.swift             # Vision OCR処理
│   │   ├── ExportService.swift          # 変換履歴エクスポート（CSV/JSON）
│   │   ├── FormulaParser/               # 数式パーサー（入力バリデーション付き）
│   │   ├── ExchangeCheck/               # 両替チェックの計算（看板の数字の解釈・上乗せ率・判定。純粋関数）
│   │   └── ...
│   ├── Extensions/              # Swift拡張（Color+Theme, String+CurrencyFormatting等）
│   ├── Utilities/               # 定数、Logger、フォーマットヘルパー、DIコンテナ
│   │   ├── Constants.swift              # アプリ定数定義（API, StoreKit, Ads, FormulaParser等）
│   │   ├── NumberFormattingHelper.swift  # 通貨・レート数値フォーマット統合ヘルパー
│   │   ├── HapticManager.swift          # 触覚フィードバック管理
│   │   ├── DIContainer.swift            # サービスロケーター型DIコンテナ
│   │   ├── AppError.swift               # エラー型定義
│   │   └── Logger.swift                 # OSLog カテゴリ定義
│   └── Resources/               # ローカライズ文字列、通貨データJSON
│       ├── en.lproj/Localizable.strings
│       ├── ja.lproj/Localizable.strings
│       └── CurrencyData.json
├── KanvertaWidgets/             # WidgetKit拡張ターゲット (iOS)
├── Shared/                      # メインアプリ・ウィジェット間の共有コード
│   ├── WidgetDataService.swift
│   ├── WidgetRateRefresher.swift # ウィジェットが自分でレートを取得（1時間より古いとき）
│   ├── WidgetDeepLink.swift      # ウィジェットのタップで開くリンク
│   └── SharedConstants.swift    # appGroupID, WidgetKey 等の共有定数
├── KanvertaTests/               # ユニットテスト
└── KanvertaUITests/             # UIテスト
```

## アーキテクチャ

**MVVM パターン**を採用。

- **Model**: SwiftData `@Model` クラス（`UserPreferences`, `FavoriteConversion`, `ConversionHistory`, `CachedExchangeRate`, `UsageFrequency`。`RateAlert` はスキーマ互換のためだけに残る）。`UserPreferences` は `AppearanceMode` enum でダークモード切替に対応。
- **ViewModel**: `@Observable` マクロを使用（例: `ConvertViewModel`）。`ModelContainer` を DI で受け取り、Service層を内部で生成。`ConvertViewModel` は `CurrencyServiceProtocol` を DIContainer 経由で取得可能。
- **View**: SwiftUI。`@Environment(\.modelContext)` でデータアクセス。`@Bindable` で ViewModel をバインド。`ContentView` で `.preferredColorScheme()` によるダークモード適用。
- **Service**: プロトコルベース（例: `CurrencyServiceProtocol`, `LocationServiceProtocol`）。API通信、キャッシュ、計算ロジックを担当。ネットワーク I/O は `URLSession.shared` を使用。`CurrencyService` はExchangeRate-API→Frankfurterのフォールバックチェーンと、暗号通貨・貴金属用のCoinGecko APIを統合。`LocationService` はCoreLocation + CLGeocoderでGPS通貨検出。
- **@MainActor ポリシー**: `CurrencyService`、`CurrencyServiceProtocol`、`HistoricalRateService`、`StoreManager`、`AdManager`、`NetworkMonitor`、`NumberFormattingHelper`、`CameraViewModel`、`LocationService` は `@MainActor` で統一。SwiftData の `mainContext` アクセスを安全に行い、冗長な `MainActor.run` ラッパーを排除。`CameraViewModel` のカメラセッション操作は `nonisolated` で `sessionQueue` 上に維持。
- **DIContainer**: `Utilities/DIContainer.swift` にサービスロケーター型のDIコンテナを実装。`KanvertaApp.init()` でサービス登録。シングルトン、遅延シングルトン、ファクトリの3種の登録パターンをサポート。`lazySingletonKeys` は `factories`/`singletons` の隣に配置。`ConvertViewModel` は `DIContainer.resolveOptional` で `CurrencyServiceProtocol` を解決。クラッシュレポートは App Store Connect Crashes を使用（外部SDK不要）。
- **Utilities**: `NumberFormattingHelper` で通貨・レートの数値フォーマットを一元管理（ロケール対応: `Locale.current` を使用、ハードコード区切り文字を排除）。
- **AppError**: 全ローカライズキーが完備（`error.api`, `error.conversion`, `error.formula`, `error.ocr`, `error.unknown.unit`）。
- **広告**: `AdManager`（シングルトン）+ `UIViewRepresentable` の `BannerAdView` で AdMob バナーを表示。
- **エクスポート**: `ExportService` で変換履歴をCSV/JSON形式でエクスポート。`HistorySheet` からShareSheet連携。
- **App Group**: メインアプリとウィジェット間で `group.com.kanverta.shared` を通じてデータ共有。

## コーディング規約

- **命名規則**: Swift API Design Guidelines に従う
- **ローカライズ**: すべてのUI文字列は `String(localized:)` を使用。`en.lproj/Localizable.strings` と `ja.lproj/Localizable.strings` で管理
- **アクセシビリティ**: `.accessibilityLabel()`, `.accessibilityHint()` を適用
- **コード構造**: `// MARK: -` コメントで機能ブロックを区切る
- **エラーハンドリング**: `AppError` enum で統一。`Logger` でカテゴリ別ログ出力。SwiftData の `context.fetch()` / `context.save()` は全て `do/catch` でエラーログ出力（`try?` による無言の失敗を排除）
- **スレッド安全性**: `CameraViewModel` の `frameCounter` は `NSLock` で保護。`nonisolated(unsafe)` は `@Observable` マクロとの互換性のために使用し、実行時の同期は `NSLock.withLock` で保証
- **Swift 6 互換**: `captureSession`/`ciContext`/`videoOutput` は `nonisolated(unsafe) let` で宣言し Swift 6 concurrency 警告ゼロを達成。これらは `let` 定数かつスレッドセーフな AVFoundation オブジェクトなので安全
- **リソース管理**: `CameraViewModel` に `deinit` を実装し、`captureSession.stopRunning()` をセッションキューで実行。OCR 結果のちらつき防止に `debounceTask`（値なし時 300ms 遅延）を使用
- **定数の一元管理**: マジックナンバーは `AppConstants` に集約。ゼロ小数通貨リストは `SharedConstants.zeroDecimalCurrencies` に定義し、メインアプリとウィジェットで共有
- **ExportService**: `JSONEncoder` + `Encodable` struct で型安全な JSON エクスポート（`JSONSerialization` は不使用）
- **パフォーマンス規約**: `NumberFormatter` はスタティックキャッシュを使用（`formatDecimal()` の `decimalFormatter2/4/6`）。辞書の再構築は避け既存キャッシュ（`CurrencyService.currencyByCode`）を再利用。`CharacterSet` 等の不変オブジェクトはスタティック定数化。`CIContext` はインスタンスプロパティとしてキャッシュ

## 重要な設定値

全ての設定値は `Constants.swift` の `AppConstants` enum に集約されている。

| 項目 | 定数パス | 値 |
|------|---------|-----|
| ExchangeRate-API URL | `AppConstants.API.exchangeRateAPIBaseURL` | `https://open.er-api.com/v6` |
| Frankfurter API URL | `AppConstants.API.frankfurterBaseURL` | `https://api.frankfurter.app` |
| CoinGecko API URL | `AppConstants.API.coinGeckoBaseURL` | `https://api.coingecko.com/api/v3` |
| APIタイムアウト | `AppConstants.API.requestTimeoutSeconds` | 15秒 |
| 履歴APIタイムアウト | `AppConstants.API.historicalRequestTimeoutSeconds` | 20秒 |
| App Group | `SharedConstants.appGroupID` | `group.com.kanverta.shared` |
| StoreKit Product ID | `AppConstants.StoreKit.removeAdsProductID` | `com.kanverta.app.removeads` |
| AdMob 広告ユニットID | `AppConstants.Ads.bannerAdUnitID` | Debug:テストID / Release:本番ID（`#if DEBUG` で切替） |
| Frankfurter URL | `AppConstants.URLs.frankfurterWebsite` | `https://www.frankfurter.app` |
| サポートメール | `AppConstants.URLs.supportEmail` | `kanverta.app@gmail.com` |
| アクセントカラー | `AppConstants.Theme.defaultAccentColorHex` | `#FF6B35` |
| キャッシュ有効期限 | `AppConstants.Limits.cacheExpirationHours` | 1時間 |
| ゼロ小数通貨 | `AppConstants.Currency.zeroDecimalCurrencies` | JPY, KRW, VND 等 |
| 数式入力最大長 | `AppConstants.FormulaParser.maxInputLength` | 500文字 |
| 数式ネスト上限 | `AppConstants.FormulaParser.maxNestingDepth` | 10階層 |
| 数式トークン上限 | `AppConstants.FormulaParser.maxTokenCount` | 200個 |
| 数値桁数上限 | `AppConstants.FormulaParser.maxNumberDigits` | 18桁 |

## テスト

- **KanvertaTests**: ユニットテスト 557 件（Bundle ID: `com.kanverta.app.tests`）
- **KanvertaUITests**: UIテスト（Bundle ID: `com.kanverta.app.uitests`）
- **StoreKit テスト**: `Configuration.storekit` ファイルで実施可能

### テスト対象
- FormulaParser（Tokenizer, Parser, Evaluator, Models, Integration）— 数式パースの全フロー
- OCRService — 通貨記号・コード検出、数値フォーマット解析（US/EU）
- ExportService — CSV/JSON エクスポート生成
- NumberFormattingHelper — 通貨・レートフォーマット
- ConvertViewModel — 入力バリデーション、バッチ更新
- Models — SwiftData モデルの初期化・デフォルト値
- SharedConstants / WidgetDataService — 共有定数・ウィジェットデータ

```bash
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16'
```

## 注意事項

- **日本語で応答すること**
- AdMob の広告ID は `#if DEBUG` で切り替え済み。Debug ビルドではテスト広告、Release ビルドでは本番広告が表示される
- `GADApplicationIdentifier`（Info.plist）は本番アプリID `ca-app-pub-2763721533442169~5190400155` に設定済み
- StoreKit テストは `Configuration.storekit` で実施可能
- ローカライズ文字列を追加する場合は 8言語すべて（en, ja, zh-Hans, ko, es, fr, de, pt-BR）に追加すること
- URL やメールアドレスは `AppConstants.URLs` に集約。ハードコードしないこと
- SwiftData の `ModelContainer` は App Group のパスに配置（ウィジェットとデータ共有のため）
- `ConvertViewModel` は入力変更時に300msのデバウンスで換算する。演算子を含む入力は換算せず（結果は「―」）、「=」（`commitFormula()`）で答えに置き換えてから換算する（`batchUpdate()` でプロパティ一括更新し、レースコンディションを防止）
- 数値フォーマットは `NumberFormattingHelper`（`Utilities/`）に統合されている。新規フォーマット処理はここに追加すること。`Locale.current` を使用しハードコード区切り文字なし
- `CurrencyService`、`HistoricalRateService`、`StoreManager`、`AdManager`、`NetworkMonitor`、`NumberFormattingHelper`、`CameraViewModel`、`LocationService` は `@MainActor` で統一。冗長な `MainActor.run` ラッパーは不要
- `Shared/SharedConstants.swift` に `appGroupID`、`WidgetKey`（UserDefaultsキー）、`zeroDecimalCurrencies` の共有定数を定義。メインアプリ・ウィジェット間で共有
- `CurrencyService` は `validateHTTPResponse()` ヘルパーでHTTPステータス検証を共通化。レート検証は `rate.isFinite && rate > 0` で NaN/Infinity も排除
- SwiftData の `context.save()` および `context.fetch()` はすべて `do/catch` でエラーログ出力。`try?` による無言の失敗を排除
- **ダークモード**: `UserPreferences.appearanceMode`（`AppearanceMode` enum: system/light/dark）で制御。`ContentView` で `.preferredColorScheme()` を適用
- **オフラインサポート**: キャッシュ期限切れ時もオフラインであれば古いキャッシュをフォールバック使用。`ConvertScreen` にオフラインバナー表示
- **FormulaParser セキュリティ制限**: 入力長(500)、ネスト深度(10)、トークン数(200)、数値桁数(18) の上限バリデーションを実装済み
- **DIContainer**: サービス登録は `KanvertaApp.registerServices()` で行う。新しいサービス追加時はここに登録すること
- **追跡しない**: App Tracking Transparency の確認は出さない。広告は `BannerAdView.nonPersonalizedRequest()`（AdMob `npa=1`）でパーソナライズなし。`PrivacyInfo.xcprivacy` も `NSPrivacyTracking = false`
- **PrivacyInfo.xcprivacy**: Apple Privacy Manifest 実装済み。デバイスID（追跡なし・第三者広告）、おおよその位置情報（アプリ機能）、UserDefaults/DiskSpace API を宣言
- **プライバシーポリシー**: `docs/privacy-policy.html` に日英両方で作成済み。ホスティング後に App Store Connect に URL 登録が必要
- **App Store 提出ガイド**: `docs/RELEASE.md` に包括的な提出手順（メタデータ、スクリーンショット要件、実機テストチェックリスト、審査リジェクト対策）を記載
- **SwiftData マイグレーション**: `Models/SchemaVersions.swift` に `SchemaV1`（VersionedSchema）と `KanvertaMigrationPlan`（SchemaMigrationPlan）を定義。`KanvertaApp.swift` で `migrationPlan: KanvertaMigrationPlan.self` を設定済み
- **ヘルプ画面**: `Views/Shared/HelpView.swift` に10セクションの使い方ガイド。設定画面（SettingsSheet）からNavigationLinkでアクセス
- **OCR 通貨コード活用**: カメラスキャンで検出された通貨コードを `ConvertViewModel.batchUpdate(from:amount:)` に引き渡し
- **InfoPlist.strings**: `NSLocationWhenInUseUsageDescription` を全8言語に設定済み
- **RateChartView**: チャート画面の全UI文字列をローカライズ済み（chart.change, chart.noData, chart.low, chart.high）
- **タブと通貨ペアの共有**: `MainTabView` が `ConvertViewModel` を1つ作り、換算タブと両替チェックタブで共有する（通貨を変えるともう一方にも反映）。ウィジェットのリンクは換算タブに切り替えてから適用。広告バナーはタブバーの下。外側はキーボードを無視し（タブバーと広告がキーボードの上に浮かないように）、両替チェックは入力中の欄を自分でスクロールして見せる
- **両替チェックの渡す側・受け取る側**: 受け取る通貨は位置（上下）ではなく通貨コードで覚える（`pinnedReceiveCode`）。換算タブで上下を入れ替えても向きは変わらない。決まるまでは「GPS の現地通貨がペアにあればそれ、なければ上の通貨」を受け取る側にし、レートを入力し始めた時点で固定する（遅れて届いた GPS で入力済みのレートが逆向きに読まれないように）。判定は画面に出す小数1桁の値（`ExchangeCheck.shownMarkup`）から出す
- **iPhone SE のレイアウト**: タブバーで換算画面の高さは SE 広告あり 495pt / なし 554pt（iPhone 16: 610 / 671、Pro Max: 705 / 773）。`ConvertLayout` の `.tight`（600pt 未満）で金額 44pt・カード内余白 6pt、テンキーのキーは `numberPadMinButtonHeight`（49pt）まで縮む
- **NumberPad 長押しクリア**: バックスペースキーを長押し（0.5秒）で入力を全クリア
- **オンボーディング スキップ**: 最終ページ以外でスキップボタン（Done）を表示
- **ConvertViewModel 履歴保存**: `persistHistory()` メソッドに統合。`saveToHistory()`（手動）と `autoSaveToHistory()`（自動）の両方がこれを呼び出す
