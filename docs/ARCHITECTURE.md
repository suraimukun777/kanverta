# Kanverta アーキテクチャ

## 概要

Kanverta は iOS 17+ / watchOS 10+ 向けの通貨換算アプリケーションです。160+ 法定通貨（ExchangeRate-API / Frankfurter デュアル構成）、暗号通貨・貴金属（CoinGecko API）のリアルタイムレート取得、OCR カメラ読み取り、GPS 通貨自動検出、旅行向けツール（チップ計算・税金計算・割り勘）、ウィジェット、Live Activity、Apple Watch 対応など多機能な通貨変換体験を提供します。

SwiftUI + SwiftData を中心に、MVVM アーキテクチャで構成されています。XcodeGen (`project.yml`) によるプロジェクト管理を採用しています。

### API 構成

| API | 用途 | 通貨数 | URL |
|-----|------|--------|-----|
| ExchangeRate-API (primary) | 法定通貨レート | 166 | `open.er-api.com/v6` |
| Frankfurter (fallback) | 法定通貨レート | 31 | `api.frankfurter.app` |
| CoinGecko | 暗号通貨・貴金属 | 76 | `api.coingecko.com/api/v3` |

## レイヤー構成

```
App (エントリポイント・初期化)
 └── Views (SwiftUI 画面・UIコンポーネント)
      └── ViewModels (ビジネスロジック・状態管理)
           └── Services (API通信・課金・広告・OCR等)
                └── Models (SwiftData 永続化モデル)
```

| レイヤー | 責務 | 主要プロパティラッパー |
|---------|------|---------------------|
| **App** | ModelContainer 初期化、Google Mobile Ads SDK 初期化、DIContainer サービス登録 | `@main` |
| **Views** | UI描画、ユーザー操作受付 | `@State`, `@Binding`, `@AppStorage`, `@Query` |
| **ViewModels** | 変換ロジック、入力処理、API呼び出し調整 | `@Observable`, `@Bindable` |
| **Services** | 外部API通信、StoreKit課金、広告管理、OCR処理、エクスポート | `@Observable` (シングルトン) |
| **Models** | SwiftData モデル定義、キャッシュ・履歴・設定の永続化 | `@Model` |

## ディレクトリ構造

```
Kanverta/
├── project.yml                          # XcodeGen プロジェクト定義
├── Kanverta/                            # メインアプリターゲット
│   ├── App/
│   │   ├── KanvertaApp.swift            # @main エントリポイント、ModelContainer 初期化
│   │   ├── ContentView.swift            # ルートView、タブ管理、初期データシード
│   │   └── AppDelegate.swift            # バックグラウンドタスク、通知デリゲート
│   ├── Models/
│   │   ├── CachedExchangeRate.swift     # 為替レートキャッシュ (@Model)
│   │   ├── ConversionHistory.swift      # 変換履歴 (@Model)
│   │   ├── FavoriteConversion.swift     # お気に入り通貨ペア (@Model)
│   │   ├── RateAlert.swift             # レートアラート (@Model)
│   │   ├── UsageFrequency.swift        # 使用頻度トラッキング (@Model)
│   │   └── UserPreferences.swift       # ユーザー設定 (@Model)
│   ├── ViewModels/
│   │   ├── ConvertViewModel.swift       # 通貨変換画面のViewModel
│   │   └── CameraViewModel.swift        # カメラ/OCR画面のViewModel
│   ├── Views/
│   │   ├── Convert/
│   │   │   ├── ConvertScreen.swift      # メイン変換画面
│   │   │   ├── CurrencyPickerSheet.swift # 通貨選択シート
│   │   │   ├── FavoritesSheet.swift     # お気に入り管理シート
│   │   │   ├── HistorySheet.swift       # 変換履歴シート
│   │   │   ├── RateAlertSheet.swift     # レートアラート設定シート
│   │   │   ├── RateChartView.swift      # 為替レートチャート
│   │   │   ├── SettingsSheet.swift      # 設定画面
│   │   │   ├── FormulaBarView.swift     # 数式入力バー
│   │   │   └── ContextPresetPills.swift # コンテキストプリセット
│   │   ├── Travel/
│   │   │   ├── TravelScreen.swift       # 旅行ツール画面
│   │   │   ├── TipCalculatorView.swift  # チップ計算
│   │   │   ├── TaxCalculatorView.swift  # 税金計算
│   │   │   └── BillSplitView.swift      # 割り勘計算
│   │   ├── Camera/
│   │   │   ├── CameraFullScreenView.swift # カメラ全画面表示
│   │   │   ├── CameraPreviewLayer.swift   # カメラプレビュー
│   │   │   └── OCROverlayView.swift       # OCR結果オーバーレイ
│   │   ├── Onboarding/
│   │   │   └── OnboardingView.swift     # オンボーディング画面
│   │   └── Shared/
│   │       ├── BannerAdView.swift       # AdMob バナー広告
│   │       ├── AnimatedSwapButton.swift # 通貨スワップボタン
│   │       ├── CameraFAB.swift          # カメラFAB
│   │       ├── EmptyStateView.swift     # 空状態表示
│   │       ├── GlassCard.swift          # グラスモーフィズムカード
│   │       ├── LoadingShimmerView.swift  # ローディングシマー
│   │       ├── NumberPadView.swift       # カスタム数字パッド
│   │       ├── PulseIndicator.swift     # パルスインジケーター
│   │       └── ShareSheet.swift         # 共有シート
│   ├── Services/
│   │   ├── CurrencyService.swift        # デュアルAPI通信（ExchangeRate-API + Frankfurter）+ CoinGecko
│   │   ├── StoreManager.swift           # StoreKit 2 課金管理（エラーリカバリ・リトライ対応）
│   │   ├── AdManager.swift              # 広告表示状態管理
│   │   ├── OCRService.swift             # Vision フレームワーク OCR
│   │   ├── HistoricalRateService.swift  # 過去レート取得（URLSession.shared）
│   │   ├── LiveActivityService.swift    # Live Activity 管理
│   │   ├── NetworkMonitor.swift         # ネットワーク接続監視
│   │   ├── RateAlertService.swift       # レートアラート管理
│   │   ├── SharingService.swift         # 変換結果共有
│   │   ├── ExportService.swift          # 変換履歴エクスポート（CSV/JSON）
│   │   ├── BillSplitService.swift       # 割り勘計算ロジック
│   │   ├── TaxCalculatorService.swift   # 税金計算ロジック
│   │   ├── TipCalculatorService.swift   # チップ計算ロジック
│   │   └── FormulaParser/
│   │       ├── Tokenizer.swift          # 数式トークナイザー
│   │       ├── Parser.swift             # 数式パーサー（入力バリデーション付き）
│   │       ├── Evaluator.swift          # 数式評価器
│   │       └── FormulaModels.swift      # 数式モデル定義
│   ├── Extensions/
│   │   ├── Color+Theme.swift            # カスタムカラー定義
│   │   ├── Date+RelativeFormatting.swift # 日付相対フォーマット
│   │   ├── Locale+CountryInfo.swift     # ロケール国情報
│   │   └── String+CurrencyFormatting.swift # 通貨フォーマット
│   ├── Utilities/
│   │   ├── Constants.swift              # アプリ定数定義（API, StoreKit, Ads, FormulaParser, Limits, Theme等）
│   │   ├── NumberFormattingHelper.swift  # 通貨・レート数値フォーマット統合ヘルパー
│   │   ├── HapticManager.swift          # 触覚フィードバック管理
│   │   ├── DIContainer.swift            # サービスロケーター型DIコンテナ
│   │   ├── AppError.swift               # エラー型定義
│   │   └── Logger.swift                 # OSLog カテゴリ定義
│   └── Resources/
│       ├── CurrencyData.json            # 通貨マスターデータ
│       ├── TaxRateData.json             # 各国税率データ
│       ├── TipCultureData.json          # 各国チップ文化データ
├── KanvertaWidgets/                     # ウィジェットターゲット
│   ├── KanvertaWidgets.swift            # WidgetBundle エントリポイント
│   ├── FavoritesWidget.swift            # お気に入りウィジェット
│   ├── QuickConvertWidget.swift         # クイック変換ウィジェット
│   ├── RateTrackerWidget.swift          # レート追跡ウィジェット
│   ├── LockScreenWidget.swift           # ロック画面ウィジェット
│   ├── LiveActivityView.swift           # Live Activity UI
│   └── Assets.xcassets/                 # ウィジェット用アセット
├── Shared/                              # App Group 共有コード
│   ├── WidgetDataService.swift          # ウィジェットデータ読み書き
│   ├── RateTrackingActivity.swift       # Activity 型共有定義
│   └── SharedConstants.swift            # appGroupID, WidgetKey 等の共有定数
├── KanvertaTests/                       # ユニットテスト
│   ├── KanvertaTests.swift
│   ├── Models/ModelTests.swift
│   ├── Services/ServiceTests.swift
│   └── ViewModels/ConvertViewModelTests.swift
└── KanvertaUITests/                     # UIテスト
    └── KanvertaUITests.swift
```

## データフロー

```
ユーザー操作 (タップ・入力・カメラ)
    │
    ▼
View (SwiftUI)
    │  @Bindable / Action
    ▼
ViewModel (@Observable)
    │  async/await
    ▼
CurrencyService (API通信 @MainActor)
    │
    ├──→ ExchangeRate-API (primary) / Frankfurter (fallback) / CoinGecko (crypto/metals)
    │       │
    │       ▼
    │    JSONDecoder → レスポンス解析
    │       │
    │       ▼
    └──→ SwiftData キャッシュ保存 (CachedExchangeRate @Model)
            │
            ▼
         View 更新 (@Query / @Observable による自動反映)
```

### スレッド方針

- **ネットワーク I/O**: `URLSession.shared` を使用し、バックグラウンドで実行。リクエスト単位で `URLRequest.timeoutInterval` を設定。
- **SwiftData 操作**: `modelContainer.mainContext` は MainActor 限定。サービスクラス自体が `@MainActor` のため、直接アクセス可能（冗長な `MainActor.run` ラッパーは不要）。
- **ViewModel / Service**: `@MainActor` で UI 状態を管理。`CurrencyService`、`HistoricalRateService`、`StoreManager`、`AdManager`、`NetworkMonitor`、`RateAlertService`、`NumberFormattingHelper`、`LocationService` もクラスレベルで `@MainActor` を適用。
- **CameraViewModel**: `@MainActor` で統一。カメラセッション操作は `nonisolated` で `sessionQueue` 上に維持。フレーム処理のコールバックから `MainActor.run` でUI状態を更新。

### オフライン時のフォールバック

1. キャッシュ有効期限内（1時間）: キャッシュから即座に返却
2. キャッシュ期限切れ: API呼び出し試行 → 失敗時は期限切れキャッシュを使用
3. キャッシュなし: `AppError.networkUnavailable` をスロー

`NetworkMonitor` がオフラインを検知すると、`ConvertScreen` にオフラインバナーを表示してユーザーに通知する。

### パフォーマンス最適化

- **CurrencyService**: `currencyInfo(for:)` を O(1) 辞書ルックアップに最適化（線形探索からの改善）
- **HistoricalRateService**: N+1 クエリを `Set<Date>` フィルタ付きバッチフェッチに修正
- **フォーマッター キャッシュ**: `Date+RelativeFormatting` の `DateFormatter` を `static let` でキャッシュ。`ConvertViewModel` の `RelativeDateTimeFormatter` も同様
- **Locale+CountryInfo**: `allCountries` を `static let` でキャッシュ
- **ExportService**: `DateFormatter` を `static let` でキャッシュ
- **NumberFormattingHelper**: `Locale.current` を使用し、ハードコードされたグループ区切り文字 `","` を排除
- **RateTrackingActivity**: レート精度をアダプティブに設定

### DIコンテナ

`DIContainer`（`Utilities/DIContainer.swift`）はサービスロケーターパターンによるDIコンテナ。`@MainActor` で安全なアクセスを保証。`lazySingletonKeys` は `factories`/`singletons` の隣に配置。

```
KanvertaApp.init()
    │  registerServices()
    ▼
DIContainer.shared
    ├── registerSingleton: StoreManager.shared, AdManager.shared
    ├── registerLazySingleton: NetworkMonitor
    └── register (factory): CurrencyServiceProtocol
```

**登録パターン:**
- **シングルトン**: 既存インスタンスをそのまま登録（`StoreManager`, `AdManager`）
- **遅延シングルトン**: 初回 `resolve()` 時に生成・キャッシュ（`NetworkMonitor`）
- **ファクトリ**: `resolve()` のたびに新インスタンスを生成（`CurrencyService`）

**ConvertViewModel の DI:**
`ConvertViewModel.init(modelContainer:)` は `DIContainer.resolveOptional` で `CurrencyServiceProtocol` を取得。DIContainer に登録がない場合はデフォルトの `CurrencyService` をフォールバック生成。

### 変換履歴エクスポート

`ExportService` は変換履歴を CSV または JSON 形式でエクスポートする。`HistorySheet` から呼び出し、`ShareSheet` 経由でファイルを共有する。一時ファイルを `FileManager.temporaryDirectory` に生成。

### ウィジェットデータフロー

```
メインアプリ
    │  syncFavoritesToWidget()
    ▼
WidgetDataService (Shared/)
    │  App Group (group.com.kanverta.shared) 経由で UserDefaults に保存
    ▼
KanvertaWidgets ターゲット
    │  WidgetDataService.loadFavorites() で読み取り
    ▼
Widget UI 描画
```

## 外部依存

| 依存 | 用途 | 管理方法 |
|------|------|---------|
| **Google Mobile Ads SDK** (11.0+) | バナー広告表示 | Swift Package Manager |
| **StoreKit 2** | App内課金（広告非表示） | Apple フレームワーク |
| **Vision** | OCR（カメラからの数値読み取り） | Apple フレームワーク |
| **WidgetKit** | ホーム画面・ロック画面ウィジェット | Apple フレームワーク |
| **ActivityKit** | Live Activity（リアルタイムレート表示） | Apple フレームワーク |
| **SwiftData** | ローカルデータ永続化 | Apple フレームワーク |
| **BackgroundTasks** | バックグラウンドレートチェック | Apple フレームワーク |
| **Frankfurter API** | 為替レートデータ（APIキー不要） | HTTP REST |

## 状態管理

### プロパティラッパー一覧

| ラッパー | 用途 | 使用箇所 |
|---------|------|---------|
| `@Observable` | ViewModel・Service の監視可能クラス | `ConvertViewModel`, `StoreManager`, `AdManager` |
| `@Bindable` | @Observable オブジェクトの双方向バインディング | View 内での ViewModel バインド |
| `@State` | View ローカル状態 | 各 View のUI状態 |
| `@AppStorage` | UserDefaults 永続化 | `hasCompletedOnboarding` 等 |
| `@Query` | SwiftData クエリ（自動更新） | `ContentView` での `UserPreferences` 取得 |
| `@Environment(\.modelContext)` | SwiftData コンテキスト注入 | データ操作が必要な View |
| `@Model` | SwiftData 永続化モデル | 全 Models/ 配下のクラス |

### シングルトンサービス

- `StoreManager.shared` - 課金状態管理
- `AdManager.shared` - 広告表示状態管理
- `DIContainer.shared` - サービスロケーター型DIコンテナ

## ウィジェット

`Shared/` ディレクトリに配置されたコードは、メインアプリ・`KanvertaWidgets`・`KanvertaWatchWidgets` の各ターゲットから参照されます。App Group (`group.com.kanverta.shared`) を介して `UserDefaults` でデータを共有します。`SharedConstants.WidgetKey` で UserDefaults キーを一元管理し、全ターゲット間の一貫性を保証します。

### ウィジェット種別

| ウィジェット | ファイル | 説明 |
|------------|--------|------|
| お気に入り | `FavoritesWidget.swift` | お気に入り通貨ペアのレート表示 |
| クイック変換 | `QuickConvertWidget.swift` | 素早い通貨変換 |
| レート追跡 | `RateTrackerWidget.swift` | 特定通貨ペアのレート監視 |
| ロック画面 | `LockScreenWidget.swift` | ロック画面用コンパクト表示 |
| Live Activity | `LiveActivityView.swift` | Dynamic Island / ロック画面でのリアルタイム表示 |

### SwiftData 共有

`ModelContainer` は App Group のコンテナURL (`Kanverta.store`) に配置され、メインアプリとウィジェット間で同一の永続ストアを参照可能です。
