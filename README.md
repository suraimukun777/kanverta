# Kanverta

iOS 17+ / watchOS 10+ 向け通貨換算アプリ。160+ 通貨のリアルタイム為替レート変換、暗号通貨・貴金属対応、OCR カメラスキャン、GPS 通貨自動検出、Apple Watch 対応、トラベルツールなどを提供。

## 主な機能

- **160+ 通貨のリアルタイム為替レート変換**（ExchangeRate-API をプライマリ、Frankfurter API をフォールバック、APIキー不要）
- **暗号通貨対応**（BTC, ETH, BNB, XRP, SOL 等 10 種 — CoinGecko API）
- **貴金属対応**（金 XAU / 銀 XAG — CoinGecko API）
- OCR カメラスキャン（価格タグ・看板から金額を読み取り即時変換）
- GPS 通貨自動検出（CoreLocation で現在地の通貨を自動選択）
- チップ計算、税金計算、割り勘機能（トラベルモード）
- お気に入り通貨ペア、変換履歴、レートアラート
- レートチャート（1W / 1M / 3M / 1Y / 2Y / 5Y の履歴グラフ表示）
- WidgetKit 対応（ホーム画面・ロック画面ウィジェット）
- ActivityKit 対応（Live Activity でレート追跡）
- **Apple Watch 対応**（watchOS アプリ + 文字盤コンプリケーション）
- 広告表示（Google AdMob）、広告除去課金（StoreKit 2）
- 8 言語ローカライズ対応（日本語・英語・中国語簡体字・韓国語・スペイン語・フランス語・ドイツ語・ポルトガル語）
- ダークモード切替（システム連動 / ライト / ダーク）
- 変換履歴エクスポート（CSV / JSON 形式）
- オフラインサポート（期限切れキャッシュのフォールバック、オフラインバナー表示）
- スプラッシュスクリーン（アプリロゴ + アニメーション、ダークモード対応）
- ヘルプ画面（11セクションの詳細使い方ガイド、全8言語対応）
- SwiftData マイグレーション対応（VersionedSchema / SchemaMigrationPlan）
- 数式入力バー（ConvertScreen 上に常時表示）
- **Swift 6 互換対応済み**（concurrency 警告ゼロ）

## 技術スタック

| カテゴリ | 技術 |
|---------|------|
| UI | SwiftUI |
| データ永続化 | SwiftData (iOS 17+) |
| ウィジェット | WidgetKit |
| ライブアクティビティ | ActivityKit |
| Apple Watch | watchOS 10+ / WidgetKit Complications |
| 為替レート API | ExchangeRate-API (primary) / Frankfurter (fallback) |
| 暗号通貨・貴金属 API | CoinGecko |
| GPS 検出 | CoreLocation / CLGeocoder |
| 広告 | Google Mobile Ads SDK (SPM) |
| 課金 | StoreKit 2 |
| OCR | Vision フレームワーク |
| ログ | OSLog |
| ビルド | XcodeGen |

## セットアップ

### 前提条件

- Xcode 16.0 以上
- iOS 17.0 以上のシミュレーターまたは実機
- watchOS 10.0 以上（Apple Watch 機能を使用する場合）
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) がインストール済み

### ビルド手順

```bash
# 1. XcodeGen でプロジェクトファイルを生成
cd Kanverta
xcodegen generate

# 2. iOS ビルド
xcodebuild -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator build

# 3. テスト実行
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 16'

# 4. watchOS ビルド（watchOS SDK が必要）
xcodebuild -project Kanverta.xcodeproj -scheme KanvertaWatch \
  -sdk watchsimulator \
  -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' build
```

## アーキテクチャ

MVVM パターンを採用。

```
App (エントリポイント・初期化)
 └── Views (SwiftUI 画面・UIコンポーネント)
      └── ViewModels (@Observable 状態管理)
           └── Services (API通信・課金・広告・OCR・GPS等)
                └── Models (SwiftData 永続化モデル)
```

### 主要コンポーネント

| コンポーネント | 役割 |
|--------------|------|
| `ConvertViewModel` | 通貨変換ロジック、デバウンス入力処理、GPS通貨自動検出 |
| `CurrencyService` | デュアルAPI通信（ExchangeRate-API + Frankfurter）、CoinGecko連携、レートキャッシュ |
| `HistoricalRateService` | 過去レート取得、5年チャートデータ管理、ダウンサンプリング |
| `LocationService` | CoreLocation + CLGeocoder による GPS 通貨検出 |
| `ExportService` | 変換履歴エクスポート（CSV/JSON、Encodable ベース） |
| `DIContainer` | サービスロケーター型 DI コンテナ |
| `NumberFormattingHelper` | 通貨・レートの数値フォーマット統合ヘルパー |
| `Constants.swift` | アプリ定数の一元管理（API, StoreKit, Ads, FormulaParser, Limits, Camera, Theme 等） |
| `SharedConstants.swift` | iOS/watchOS/Widget 間の共有定数（App Group, WidgetKey, zeroDecimalCurrencies） |

### API 構成

| API | 用途 | 通貨数 | 制限 |
|-----|------|--------|------|
| ExchangeRate-API (primary) | 法定通貨レート | 166 | 無制限・キー不要 |
| Frankfurter (fallback) | 法定通貨レート | 31 | 無制限・キー不要 |
| CoinGecko | 暗号通貨・貴金属 | 76 | 無料枠あり・キー不要 |

### スレッド方針

- ネットワーク I/O: `URLSession.shared` でバックグラウンド実行
- SwiftData 操作: `modelContainer.mainContext` は MainActor 限定
- ViewModel / Service: `@MainActor` で UI 状態管理。`CurrencyService`、`HistoricalRateService`、`StoreManager`、`AdManager`、`NetworkMonitor`、`RateAlertService`、`NumberFormattingHelper`、`LocationService` も `@MainActor` で統一
- `CameraViewModel`: `@MainActor` で統一、カメラセッション操作は `nonisolated` で `sessionQueue` 上に維持。フレームカウンタは `NSLock` で同期保護。`captureSession`/`ciContext`/`videoOutput` は `nonisolated(unsafe) let` で Swift 6 互換
- プロトコル: `CurrencyServiceProtocol` は `@MainActor` で宣言し、Swift 6 互換性を確保
- OCR 結果デバウンス: 値あり→即時更新、値なし→300ms 遅延で UI のちらつきを防止

## ディレクトリ構成

```
Kanverta/
├── Kanverta/               # メインアプリターゲット (iOS)
│   ├── App/                # エントリポイント、AppDelegate、ContentView
│   ├── Models/             # SwiftData @Model (6ファイル)
│   ├── ViewModels/         # @Observable ViewModel (2ファイル)
│   ├── Views/              # SwiftUI Views (30+ ファイル)
│   │   ├── Convert/        # 通貨変換画面 (ConvertScreen, CurrencyPicker, Chart等)
│   │   ├── Travel/         # トラベルモード (Tip, Tax, BillSplit)
│   │   ├── Camera/         # OCRカメラ
│   │   ├── Onboarding/     # オンボーディング
│   │   └── Shared/         # 共通UIコンポーネント、スプラッシュスクリーン
│   ├── Services/           # ビジネスロジック (16ファイル)
│   │   ├── CurrencyService.swift      # デュアルAPI + CoinGecko
│   │   ├── LocationService.swift      # GPS通貨検出
│   │   ├── FormulaParser/             # 数式パーサー
│   │   └── ...
│   ├── Extensions/         # Swift 拡張 (4ファイル)
│   ├── Utilities/          # 定数、エラー型、Logger、フォーマットヘルパー、HapticManager
│   └── Resources/          # ローカライズ (8言語)、通貨データJSON
├── KanvertaWidgets/        # WidgetKit 拡張ターゲット (iOS)
├── KanvertaWatch/          # Apple Watch アプリターゲット (watchOS)
├── KanvertaWatchWidgets/   # Watch コンプリケーションターゲット (watchOS)
├── Shared/                 # App Group 共有コード
├── KanvertaTests/          # ユニットテスト
├── KanvertaUITests/        # UIテスト
└── docs/                   # ドキュメント
    ├── ARCHITECTURE.md     # 詳細アーキテクチャ
    ├── COMPETITOR_ANALYSIS.md # 競合分析
    ├── RELEASE.md          # App Store 公開チェックリスト
    └── privacy-policy.html # プライバシーポリシー
```

### パフォーマンス最適化

| 対象 | 最適化内容 |
|------|-----------|
| `NumberFormattingHelper` | `formatDecimal()` の `NumberFormatter` をスタティックキャッシュ化（変換ごとの不要なアロケーション排除） |
| `CurrencyPickerSheet` | 検索時の辞書構築を `CurrencyService.currencyByCode` の再利用に置換（160+通貨の毎キーストローク再構築を排除） |
| `ConvertViewModel` | `isValidInput` の `CharacterSet` をスタティック定数化 |
| `RateChartView` | `minRate`/`maxRate` を1回のイテレーションで算出する `rateBounds` に統合 |
| `FormulaBarView` | `formulaText()` の重複呼び出しを排除 |
| `CameraViewModel` | `CIContext` をインスタンスプロパティとしてキャッシュ（毎フレーム生成を排除） |

## テスト

387 件のユニットテストが全通過。

```bash
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests
```

### テストカバレッジ

| カテゴリ | テストスイート | 内容 |
|---------|--------------|------|
| FormulaParser | TokenizerTests, ParserTests, EvaluatorTests, FormulaModelsTests, FormulaIntegrationTests | トークン化、パース、評価、エラーケース、統合テスト |
| Services | OCRServiceTests, OCRServiceExtendedTests, ExportServiceTests, ExportServiceExtendedTests, CalculatorServiceTests, HistoricalRateServiceTests, SharingServiceTests, ServiceTests | OCR値抽出、エクスポート、計算ロジック |
| Utilities | NumberFormattingHelperTests, NumberFormattingHelperExtendedTests, ConstantsTests, DIContainerTests | 数値フォーマット、定数検証、DI |
| Models | ModelTests | SwiftData モデルの初期化・デフォルト値 |
| ViewModels | ConvertViewModelTests | 入力バリデーション、バッチ更新 |
| Shared | SharedConstantsTests, WidgetDataServiceTests | 共有定数、ウィジェットデータ |

## 設定値

全ての設定値は `Utilities/Constants.swift` の `AppConstants` enum に集約。

- `AppConstants.API` - API URL（ExchangeRate-API / Frankfurter / CoinGecko）、タイムアウト値
- `AppConstants.StoreKit` - 課金 Product ID
- `AppConstants.BackgroundTask` - BGTask 識別子
- `AppConstants.Ads` - AdMob 広告ユニットID
- `AppConstants.FormulaParser` - 数式入力のセキュリティ制限（入力長、ネスト深度、トークン数、桁数上限）
- `AppConstants.Limits` - キャッシュ期限、最大件数等
- `AppConstants.Currency` - ゼロ小数通貨リスト（22通貨）
- `AppConstants.URLs` - 外部URL、サポートメールアドレス
- `AppConstants.Theme` - デフォルトアクセントカラー
- `AppConstants.Timing` - デバウンス、バックグラウンド更新間隔
- `AppConstants.Animation` - アニメーション時間
- `AppConstants.Layout` - UI レイアウト定数

## App Store 公開準備

詳細な提出ガイドは `docs/RELEASE.md` を参照。

### 実装済み

- App Tracking Transparency (ATT) ダイアログ
- PrivacyInfo.xcprivacy（Apple Privacy Manifest）
- プライバシーポリシー HTML（`docs/privacy-policy.html`、日本語・英語）
- AdMob 本番ID 設定（Debug はテストID / Release は本番ID）
- 8 言語ローカライズ（254 キー × 8 言語、完全一致）
- Swift 6 互換（concurrency 警告ゼロ）
- ユニットテスト 387 件通過

### 提出前に要対応

- [ ] `DEVELOPMENT_TEAM` を `project.yml` に設定
- [ ] `PrivacyInfo.xcprivacy` に位置情報データ収集宣言を追加
- [ ] `SKAdNetworkItems` に Google AdMob 推奨の全 ID を追加
- [ ] プライバシーポリシー URL をホスティング・App Store Connect に登録
- [ ] 実機テスト（カメラ OCR、GPS、Live Activity、ウィジェット、Watch、IAP）

## 注意事項

- AdMob の広告ユニットID は `#if DEBUG` で切り替え（`Constants.swift`）。本番ビルドでは自動的に本番IDが使用される
- `GADApplicationIdentifier`（Info.plist / project.yml）は本番アプリIDに設定済み
- ローカライズ文字列を追加する場合は 8 言語すべての `.lproj` に追加すること
- 数値フォーマットは `NumberFormattingHelper` に統合。新規フォーマット処理はここに追加すること
- 新しいサービスを追加する場合は `KanvertaApp.registerServices()` で DIContainer に登録すること
- URL やメールアドレスは `AppConstants.URLs` に集約
- watchOS ビルドには watchOS SDK のインストールが必要（project.yml の KanvertaWatch 依存は SDK インストール後にアンコメントする）
