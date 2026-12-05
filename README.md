# Kanverta — 通貨換算アプリ（iOS）

[App Store で公開中](https://apps.apple.com/jp/app/kanverta/id6760293947)。個人で企画・設計・実装・リリースまで行っている iOS アプリです。

旅行先で「この値段は日本円でいくら？」をすぐ確かめるためのアプリで、値札をカメラで読み取ったり、「1200 × 3」のような計算をそのまま入力したりして換算できます。

<p>
  <img src="screenshots/v1.0.1/iphone-ja/01-scan.png" width="19%">
  <img src="screenshots/v1.0.1/iphone-ja/02-formula.png" width="19%">
  <img src="screenshots/v1.0.1/iphone-ja/03-convert.png" width="19%">
  <img src="screenshots/v1.0.1/iphone-ja/04-chart.png" width="19%">
  <img src="screenshots/v1.0.1/iphone-ja/05-widgets.png" width="19%">
</p>

## できること

- 160 以上の通貨と、暗号通貨・金・銀の換算
- カメラで値札や看板の金額を読み取って換算（Vision）
- 「1200 × 3 + 500」のような数式をそのまま入力して換算
- 現在地から現地の通貨を自動で選択（CoreLocation）
- 1 週間〜5 年のレートのグラフ
- ホーム画面・ロック画面のウィジェット（タップでそのペアの換算画面を開く）
- お気に入り・履歴（CSV / JSON で書き出し）
- オフラインでも、最後に取得したレートで換算
- 8 言語対応、ダークモード対応
- 広告（AdMob）と、広告を消す課金（StoreKit 2）

## 技術

| | |
|---|---|
| 言語・UI | Swift、SwiftUI（`@Observable`）、iOS 17 以上 |
| 保存 | SwiftData（`VersionedSchema` でスキーマの移行に対応） |
| ウィジェット | WidgetKit、App Group でアプリとデータを共有 |
| 外部 API | ExchangeRate-API（メイン）、Frankfurter（予備）、CoinGecko（暗号通貨・金属）。いずれも API キー不要 |
| その他 | Vision（文字認識）、CoreLocation、StoreKit 2、Google Mobile Ads |
| ビルド・テスト | XcodeGen、XCTest / XCUITest |

## 設計で工夫したところ

- **数式の入力**：字句解析 → 構文解析 → 評価の 3 段に分けたパーサーを自作しました（`Kanverta/Services/FormulaParser/`）。入力の長さ・括弧の深さ・桁数に上限を設け、極端な入力でも固まらないようにしています。
- **レートが取れないときの動き**：メインの API が落ちたら予備の API に切り替え、どちらも使えないときは期限切れのキャッシュで換算を続けます。画面にはオフラインであることを表示します。
- **カメラの読み取り**：円やウォンのように小数のない通貨では、値札の「¥1.234」の点を小数点ではなく桁区切りとして読み、1,234 円として扱います。読み取った金額は通貨ごとの桁数に丸めて入力欄に入れます。
- **ウィジェット**：ウィジェット自身が 1 時間ごとにレートを取りに行くので、アプリを開かなくても新しい値が出ます。タップするとそのペアの換算画面を開きます（`kanverta://convert?from=&to=`）。
- **画面の小さい端末**：iPhone SE でも、広告を出したまま入力キーと結果がすべて収まるように、画面の高さに合わせて文字とキーの大きさを変えています。

## テスト

ユニットテスト 504 件、UI テスト 17 件。数式のパーサー、レートの取得と予備への切り替え、数値の書式、ウィジェットのデータ、画面の配置の計算などを確かめています。

```bash
brew install xcodegen
xcodegen generate
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

## ディレクトリ

```
Kanverta/            アプリ本体
  App/               起動・画面の土台
  Views/             SwiftUI の画面
  ViewModels/        画面の状態
  Services/          レート取得・数式・課金・広告・位置情報など
  Models/            SwiftData のモデル
KanvertaWidgets/     ウィジェット
Shared/              アプリとウィジェットの共有コード
KanvertaTests/       ユニットテスト
KanvertaUITests/     UI テスト
docs/                設計書・リリース手順
```

## 開発の進め方

Claude Code を使って開発しています。機能を足すときは、先に設計書と実装計画を書き（`docs/superpowers/specs/`・`plans/`）、テストを先に書いてから実装し、最後に別のレビューを通す流れにしています。AI への作業指示は `CLAUDE.md` にまとめています。
