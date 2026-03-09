# Kanverta リリース手順 & App Store 提出ガイド

## 前提条件

- **Apple Developer Program** に加入済み（年額 $99）
- **Xcode 16** 以上がインストールされた macOS 環境
- **XcodeGen** がインストール済み（`brew install xcodegen`）
- **Google AdMob アカウント** を保有
- **実機テスト用 iPhone**（iOS 17.0+）
- **Apple Watch**（watchOS 10.0+）※ Watch アプリをテストする場合

---

## Step 1: Apple Developer Program 登録

1. [developer.apple.com](https://developer.apple.com) にアクセスし、Apple Developer Program に登録する
2. **Certificates, Identifiers & Profiles** で以下を設定する

### App ID の作成

以下の4つの App ID を作成する:

| App ID | Identifier | 必要な Capability |
|--------|-----------|-----------------|
| メインアプリ | `com.kanverta.app` | App Groups, In-App Purchase |
| iOS Widget | `com.kanverta.app.widgets` | App Groups |
| watchOS アプリ | `com.kanverta.app.watchkitapp` | App Groups |
| watchOS Widget | `com.kanverta.app.watchkitapp.widgets` | App Groups |

- **App Groups** はすべて `group.com.kanverta.shared` を指定

### Provisioning Profile の作成

- Development / Distribution 用の Provisioning Profile をそれぞれ作成
- 上記4つのターゲットすべてに必要

---

## Step 2: AdMob 本番設定（設定済み）

AdMob の本番ID は既に設定済みです。

- **App ID**: `ca-app-pub-2763721533442169~5190400155`（`Info.plist` / `project.yml`）
- **バナー広告ユニット ID**: `ca-app-pub-2763721533442169/3893154995`（`Constants.swift` で `#if DEBUG` 切り替え）

Debug ビルドではテスト広告が表示され、Release（Archive）ビルドでは本番広告が表示されます。

### SKAdNetwork 設定に関する注意

現在 `project.yml` の `SKAdNetworkItems` には `cstr6suwn9.skadnetwork` のみ設定されています。
Google AdMob が推奨する SKAdNetwork ID は多数あるため、以下を確認してください:

- [Google AdMob SKAdNetwork ID リスト](https://developers.google.com/admob/ios/ios14#skadnetwork)
- 最新の SKAdNetwork ID をすべて `project.yml` の `SKAdNetworkItems` に追加すること

---

## Step 3: App Store Connect 設定

### 3.1 新規 App の作成

1. [App Store Connect](https://appstoreconnect.apple.com) にログインする
2. **マイ App** > **+** > **新規 App** を選択
3. 以下を入力:
   - **プラットフォーム**: iOS
   - **名前**: Kanverta
   - **プライマリ言語**: 日本語（または英語）
   - **Bundle ID**: `com.kanverta.app`
   - **SKU**: `kanverta-app`

### 3.2 App カテゴリ

- **プライマリカテゴリ**: ファイナンス（Finance）
- **セカンダリカテゴリ**: 旅行（Travel）※任意

### 3.3 年齢レーティング

以下の基準で申請する:

| 項目 | 回答 |
|------|------|
| 暴力的なコンテンツ | なし |
| 性的コンテンツ | なし |
| ギャンブル | なし |
| アルコール・タバコ・ドラッグ | なし |
| 医療情報 | なし |
| 無制限のウェブアクセス | なし |

**結果**: 4+ （全年齢対象）

※ ただし、プライバシーポリシーで「13歳未満は対象外」と記載しているため、レビュー時に整合性を確認すること。

### 3.4 App 内課金の作成

1. **App 内課金** > **+** を選択
2. 以下を設定:
   - **種別**: 非消耗型（Non-Consumable）
   - **参照名**: 広告を非表示
   - **製品 ID**: `com.kanverta.app.removeads`
   - **価格**: Tier 1（約 ¥160 / $1.99）
   - **表示名**: 広告を非表示 / Remove Ads
   - **説明**: バナー広告を永久に非表示にします / Permanently remove banner ads
3. **審査に関する情報** にスクリーンショットを添付する

### 3.5 スクリーンショットの準備

App Store Connect では以下のスクリーンショットが必要:

#### 必須（iPhone）

| デバイスクラス | 必須サイズ | 対応シミュレータ |
|--------------|-----------|----------------|
| 6.9 インチ（iPhone 16 Pro Max） | 1320 x 2868 px | iPhone 16 Pro Max |
| 6.7 インチ（iPhone 16 Plus / 15 Pro Max） | 1290 x 2796 px | iPhone 16 Plus |
| 6.5 インチ（iPhone 14 Plus） | 1284 x 2778 px | iPhone 14 Plus |
| 5.5 インチ（iPhone 8 Plus） | 1242 x 2208 px | iPhone 8 Plus |

#### 任意（iPad）

| デバイスクラス | サイズ |
|--------------|-------|
| 13 インチ（iPad Pro） | 2048 x 2732 px |
| 12.9 インチ（iPad Pro 3rd gen+） | 2048 x 2732 px |

#### 推奨するスクリーンショットの内容（5-10枚）

1. **メイン変換画面** — 通貨変換の基本操作
2. **通貨ペア選択画面** — 160+通貨の一覧
3. **レートチャート画面** — 為替レート推移グラフ
4. **カメラOCRスキャン** — 価格読み取り機能
5. **旅行ツール画面** — チップ計算・税金計算・割り勘
6. **ウィジェット表示例** — ホーム画面ウィジェット
7. **ライブアクティビティ** — ロック画面でのレート追跡
8. **Apple Watch** — watchOS アプリ
9. **ダークモード** — ダークモードでの表示
10. **オンボーディング** — 初回起動画面

### 3.6 アプリ説明文

#### 日本語（メイン）

```
Kanverta - あなたのスマート通貨換算パートナー

リアルタイム為替レートで160以上の通貨を瞬時に変換。旅行・出張・オンラインショッピングに欠かせない通貨換算アプリです。

主な機能:
- 160以上の法定通貨に対応（リアルタイムレート）
- ビットコイン、イーサリアムなど主要暗号通貨に対応
- 金・銀などの貴金属レートにも対応
- カメラで価格タグ・看板をスキャンして即座に変換（OCR）
- GPSで現地通貨を自動検出
- レートチャートで為替推移を確認（1週間〜5年）
- チップ計算、税金計算、割り勘機能（トラベルモード）
- ホーム画面ウィジェットで常にレートを確認
- Live Activityでロック画面にレートを表示
- Apple Watch対応（文字盤コンプリケーション付き）
- レートアラートで目標レートを通知
- オフラインキャッシュで通信環境がなくても使える
- 8言語対応（日本語、英語、中国語、韓国語、スペイン語、フランス語、ドイツ語、ポルトガル語）
- ダークモード対応
- 広告除去オプション（買い切り）

海外旅行の強い味方。空港で、レストランで、ショッピングで — いつでもどこでも正確な通貨換算を。
```

#### 英語

```
Kanverta - Your Smart Currency Companion

Instantly convert 160+ currencies with real-time exchange rates. The essential currency converter for travel, business, and online shopping.

Key Features:
- 160+ fiat currencies with real-time rates
- Major cryptocurrencies (Bitcoin, Ethereum, and more)
- Precious metals (Gold, Silver)
- Camera OCR: scan price tags and signs for instant conversion
- GPS auto-detection of local currency
- Rate charts with historical data (1W to 5Y)
- Travel tools: tip calculator, tax calculator, bill splitter
- Home screen widgets for quick rate checks
- Live Activity for lock screen rate tracking
- Apple Watch app with complications
- Rate alerts for target exchange rates
- Offline cache for use without connectivity
- 8 languages supported
- Dark mode
- One-time purchase to remove ads

Your perfect travel companion. At the airport, restaurant, or while shopping — accurate currency conversion anytime, anywhere.
```

### 3.7 キーワード（各言語100文字以内）

**日本語:**
```
通貨換算,為替レート,通貨変換,外貨両替,為替計算,旅行,海外旅行,チップ計算,暗号通貨,ビットコイン,ウィジェット,OCR,カメラ,レートアラート
```

**英語:**
```
currency converter,exchange rate,money converter,travel,forex,tip calculator,bitcoin,crypto,widget,OCR,scanner,live rate,watch
```

### 3.8 プライバシーポリシー URL

- `docs/privacy-policy.html` を以下のいずれかでホスティングする:
  - GitHub Pages（推奨: 無料、簡単）
  - Firebase Hosting
  - 独自ドメイン
- App Store Connect にホスティング後の URL を設定する
- サポート URL も同様に設定（同じページでも可）

### 3.9 App Store Connect プライバシー質問

App Store Connect の「Appのプライバシー」セクションで以下を回答:

| データの種類 | 収集有無 | 用途 | ユーザーにリンク | トラッキング |
|-------------|---------|------|----------------|------------|
| デバイスID（広告ID/IDFA） | はい | 第三者広告（AdMob） | いいえ | はい |
| おおよその位置情報 | はい | アプリ機能（GPS通貨検出）、第三者広告 | いいえ | いいえ |
| 使用状況データ | はい | 第三者広告（AdMob） | いいえ | いいえ |

---

## Step 4: ビルド & 提出

### 4.1 project.yml の DEVELOPMENT_TEAM 設定

```yaml
settings:
  base:
    DEVELOPMENT_TEAM: "<Apple Developer Team ID>"
```

Team ID は [Apple Developer](https://developer.apple.com/account) の **Membership Details** で確認できる。

### 4.2 ビルド前クリーンアップ

```bash
# AppIcon.appiconset 内のバックアップファイルを削除
rm Kanverta/Assets.xcassets/AppIcon.appiconset/AppIcon_old.bak
rm Kanverta/Assets.xcassets/AppIcon.appiconset/AppIcon.png.bak
```

### 4.3 プロジェクト生成

```bash
cd /path/to/Kanverta
xcodegen generate
```

### 4.4 Archive & アップロード

1. Xcode でプロジェクトを開く
2. **Product** > **Destination** > **Any iOS Device** を選択
3. **Product** > **Archive** を実行
4. Archive 完了後、**Distribute App** > **App Store Connect** を選択
5. **Upload** を実行

### 4.5 TestFlight でベータテスト

1. App Store Connect でアップロードされたビルドを確認する
2. **TestFlight** タブで内部テスターを追加する
3. テスターにビルドを配信し、以下を確認する:
   - 通貨変換が正常に動作すること
   - AdMob バナー広告が表示されること
   - App 内課金（広告非表示）が正常に動作すること
   - ウィジェットが正常に表示されること
   - カメラ OCR が動作すること
   - GPS 通貨検出が動作すること
   - オフライン時にキャッシュが機能すること
   - Apple Watch アプリが連携すること
   - Live Activity が正常に動作すること
   - ATT ダイアログが表示されること

### 4.6 審査提出

1. App Store Connect で **App のバージョン情報** を入力する
2. ビルドを選択する
3. **審査のために送信** をクリックする

#### 審査メモ（Review Notes）の記載例

```
テストアカウントは不要です。
アプリ内課金「Remove Ads」はバナー広告の非表示機能です。
カメラ機能は価格タグ・看板のOCR読み取りに使用されます。
位置情報は旅行先の現地通貨を自動検出するために使用されます。
```

---

## Step 5: 実機テスト必須チェックリスト

以下の機能はシミュレータではテストできません。**審査提出前に必ず実機で検証してください。**

### 5.1 カメラ OCR スキャン

- [ ] カメラ権限ダイアログが正しく表示される
- [ ] 権限を拒否した場合、設定画面への誘導UIが表示される
- [ ] 価格タグ（数字）を正しく読み取れる
- [ ] 通貨コード付き金額（例: $19.99, ¥1,500）を認識する
- [ ] 読み取った値が変換画面に正しく反映される
- [ ] 暗い環境でもある程度動作する

### 5.2 GPS 通貨検出

- [ ] 位置情報権限ダイアログが正しく表示される
- [ ] 現在地の通貨コードが正しく検出される
- [ ] 権限を拒否した場合でもアプリが正常に動作する
- [ ] VPN 等で異なる地域を模擬した場合の挙動確認

### 5.3 Live Activity（ロック画面）

- [ ] Live Activity が正しく開始される
- [ ] ロック画面にレート情報が表示される
- [ ] Dynamic Island 対応機種で正しく表示される
- [ ] Live Activity の更新が反映される
- [ ] Live Activity を終了できる

### 5.4 ホーム画面ウィジェット

- [ ] ウィジェットギャラリーに Kanverta のウィジェットが表示される
- [ ] Small / Medium / Large サイズが正しく表示される
- [ ] ウィジェットのレートが更新される
- [ ] ウィジェットをタップするとアプリが開く

### 5.5 Apple Watch アプリ

- [ ] Watch アプリがインストール・起動できる
- [ ] 通貨変換が正しく動作する
- [ ] Digital Crown で操作できる
- [ ] 文字盤コンプリケーション（Circular / Rectangular / Inline / Corner）が表示される
- [ ] コンプリケーションのレートが更新される

### 5.6 StoreKit 2 App 内課金（サンドボックス環境）

- [ ] 商品情報（価格・名前・説明）が正しく表示される
- [ ] 購入フローが完了する
- [ ] 購入後にバナー広告が非表示になる
- [ ] 「購入を復元」が正しく動作する
- [ ] 購入失敗・キャンセル時のエラーハンドリング
- [ ] サンドボックスアカウントでのテスト確認

### 5.7 AdMob 広告表示

- [ ] Release ビルドでバナー広告が表示される
- [ ] 広告が適切なサイズで表示される（Safe Area 内）
- [ ] 広告の読み込みに失敗した場合のフォールバック動作
- [ ] 課金後に広告が非表示になること

### 5.8 App Tracking Transparency

- [ ] ATT ダイアログがオンボーディング完了後に表示される
- [ ] 「許可」を選択した場合、パーソナライズ広告が配信される
- [ ] 「許可しない」を選択した場合でもアプリの全機能が使える
- [ ] ATT ダイアログは1回のみ表示される（2回目以降は表示されない）

### 5.9 プッシュ通知（レートアラート）

- [ ] レートアラートを設定できる
- [ ] 目標レートに到達した時に通知が届く
- [ ] バックグラウンドタスク (`com.kanverta.ratecheck`) が正しく動作する

### 5.10 ネットワーク・オフライン

- [ ] 機内モードでアプリを起動しても前回キャッシュで動作する
- [ ] オフラインバナーが表示される
- [ ] ネットワーク復帰後にレートが自動更新される

---

## Step 6: よくある審査リジェクト理由と対策

### 6.1 プライバシー関連

| リジェクト理由 | 対策 | ステータス |
|--------------|------|----------|
| プライバシーポリシーURLが未設定 | GitHub Pages 等でホスティングして登録 | 要対応 |
| PrivacyInfo.xcprivacy の不備 | 位置情報のデータ収集宣言を追加（下記参照） | 要対応 |
| ATT 未実装 | 実装済み（`KanvertaApp.swift`） | 完了 |
| NSCameraUsageDescription が不十分 | 具体的な説明を8言語で記載済み | 完了 |
| NSLocationWhenInUseUsageDescription が不十分 | 具体的な説明を8言語で記載済み | 完了 |
| NSUserTrackingUsageDescription が不十分 | 8言語で記載済み | 完了 |

#### PrivacyInfo.xcprivacy への位置情報宣言追加が必要

現在の `PrivacyInfo.xcprivacy` には位置情報のデータ収集が宣言されていません。
アプリが CoreLocation を使用して GPS 通貨検出を行っているため、以下のデータ収集宣言を追加する必要があります:

```xml
<dict>
    <key>NSPrivacyCollectedDataType</key>
    <string>NSPrivacyCollectedDataTypeCoarseLocation</string>
    <key>NSPrivacyCollectedDataTypeLinked</key>
    <false/>
    <key>NSPrivacyCollectedDataTypeTracking</key>
    <false/>
    <key>NSPrivacyCollectedDataTypePurposes</key>
    <array>
        <string>NSPrivacyCollectedDataTypePurposeAppFunctionality</string>
    </array>
</dict>
```

### 6.2 機能関連

| リジェクト理由 | 対策 |
|--------------|------|
| プレースホルダーコンテンツ | ダミーテキスト・画像がないことを確認 |
| 壊れたリンク | アプリ内の外部リンク（Frankfurter等）が有効か確認 |
| 課金後に価値が提供されない | 広告非表示が正しく機能するか確認 |
| クラッシュ | 全画面遷移・エッジケースでのクラッシュをテスト |
| 不完全な機能 | 「Coming Soon」等の未実装表示がないか確認 |

### 6.3 メタデータ関連

| リジェクト理由 | 対策 |
|--------------|------|
| スクリーンショットが実際のアプリと異なる | シミュレータで最新版のスクリーンショットを撮影 |
| 説明文が実際の機能と不一致 | 説明文の各機能が実際に動作するか確認 |
| キーワードに不適切な語句 | 競合アプリ名・商標を含めない |

### 6.4 技術関連

| リジェクト理由 | 対策 |
|--------------|------|
| プライベートAPI使用 | ビルド時に警告がないか確認 |
| IPv6 非対応 | URLSession ベースのため問題なし（確認済み） |
| 64ビット非対応 | Xcode 16 / Swift 5.9 のため問題なし |

---

## Step 7: 提出前チェックリスト

### コード & ビルド

- [x] AdMob App ID が本番用に設定済み（`project.yml` / `Info.plist`）
- [x] AdMob 広告ユニット ID が `#if DEBUG` で切り替え済み（`Constants.swift`）
- [x] ATT（App Tracking Transparency）実装済み（`KanvertaApp.swift`）
- [x] PrivacyInfo.xcprivacy 作成済み（DeviceID、UserDefaults、DiskSpace 宣言）
- [x] プライバシーポリシー HTML 作成済み（`docs/privacy-policy.html`）
- [x] 8言語ローカライズ完了（en, ja, zh-Hans, ko, es, fr, de, pt-BR）
- [x] 全8言語で InfoPlist.strings 設定済み（Camera, Location, Tracking）
- [x] Localizable.strings 全8言語で254キー一致
- [x] App Icon 1024x1024 PNG 設定済み
- [x] SwiftData マイグレーション設定済み
- [x] StoreKit 2 課金実装済み（エラーリカバリ・リトライ対応）
- [ ] `DEVELOPMENT_TEAM` を設定する（`project.yml`）
- [ ] PrivacyInfo.xcprivacy に位置情報データ収集を追加する
- [ ] SKAdNetworkItems に Google AdMob 推奨の全 ID を追加する
- [ ] AppIcon.appiconset 内の .bak ファイルを削除する
- [ ] `xcodegen generate` でプロジェクトが正常に生成されること
- [ ] Release ビルドがエラーなくコンパイルされること
- [ ] 全ユニットテスト (`KanvertaTests`) がパスすること
- [ ] 全UIテスト (`KanvertaUITests`) がパスすること

### App Store Connect

- [ ] App Store Connect でアプリが作成済み
- [ ] App 内課金 (`com.kanverta.app.removeads`) が作成済み
- [ ] プライバシーポリシー URL がホスティング・登録済み
- [ ] サポート URL が登録済み
- [ ] アプリ説明文が全対応言語で入力済み
- [ ] キーワードが設定済み
- [ ] カテゴリが「ファイナンス」に設定済み
- [ ] 年齢レーティングが設定済み
- [ ] スクリーンショットが全必須サイズで準備済み（6.9, 6.7, 6.5, 5.5 インチ）
- [ ] App Groups (`group.com.kanverta.shared`) が Developer Portal で設定済み
- [ ] 審査メモ（Review Notes）が記入済み

### 実機テスト

- [ ] カメラ OCR が実機で動作確認済み
- [ ] GPS 通貨検出が実機で動作確認済み
- [ ] Live Activity が実機で動作確認済み
- [ ] ウィジェットが実機で動作確認済み
- [ ] Apple Watch アプリが実機で動作確認済み
- [ ] StoreKit 2 サンドボックス購入が動作確認済み
- [ ] AdMob 広告が Release ビルドで表示確認済み
- [ ] ATT ダイアログが表示確認済み
- [ ] オフラインキャッシュが動作確認済み

---

## 監査結果サマリ（2026-03-09 実施）

### プライバシー & コンプライアンス

| 項目 | ステータス | 備考 |
|------|----------|------|
| PrivacyInfo.xcprivacy | 要修正 | 位置情報データ収集の宣言が欠落 |
| プライバシーポリシー HTML | 合格（軽微な改善推奨） | GPS通貨検出の独立セクション追加を推奨 |
| ATT 実装 | 合格 | `KanvertaApp.swift` で適切に実装 |
| Info.plist 権限キー | 合格 | Camera, Location, Tracking の3キーすべて設定済み |
| InfoPlist.strings | 合格 | 全8言語で3キーずつ翻訳済み |
| AdMob Debug/Release 切替 | 合格 | `#if DEBUG` で適切に切り替え |
| GADApplicationIdentifier | 合格 | 本番 App ID 設定済み |
| SKAdNetworkItems | 要修正 | 1件のみ。AdMob推奨の全IDを追加すべき |

### ローカライズ

| 項目 | ステータス | 備考 |
|------|----------|------|
| 8言語ディレクトリ | 合格 | en, ja, zh-Hans, ko, es, fr, de, pt-BR すべて存在 |
| Localizable.strings キー一致 | 合格 | 全言語254キーで完全一致 |
| InfoPlist.strings | 合格 | 全言語で Camera, Location, Tracking の3キー翻訳済み |

### ビルド設定

| 項目 | ステータス | 備考 |
|------|----------|------|
| DEVELOPMENT_TEAM | 未設定 | 空文字列。提出前に Team ID を設定すること |
| Bundle ID | 合格 | `com.kanverta.app` |
| バージョン | 合格 | 1.0.0 (build 1) |
| デプロイターゲット | 合格 | iOS 17.0 / watchOS 10.0 |
| App Icon | 合格（クリーンアップ必要） | 1024x1024 PNG 設定済み。.bak ファイルを削除すること |
