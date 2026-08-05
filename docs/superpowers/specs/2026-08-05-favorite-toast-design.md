# ★タップ時のトースト表示 — 設計仕様

**日付**: 2026-08-05
**状態**: ユーザー承認済みの設計をもとに作成

## 背景

ツールバーの★は「今のペアのお気に入り登録トグル」になった（`2026-08-04-favorites-star-redesign-design.md`）。当初は「星の見た目の変化と触覚フィードバックで足りる」としてトーストを作らない判断をしたが、実機で触った結果、操作の結果を言葉で確認したいという要望が出た。

## 決定事項

1. ★タップ時、ナビゲーションバー直下にトーストをスライドインさせ、約2秒で自動的に消す
2. 追加・解除の**両方**で出す
3. 長押しで一覧を開いたときは出さない（登録操作をしていないため）
4. 既存の `offlineBanner` の様式を踏襲し、新しい見た目の語彙を増やさない

## 1. 表示仕様

| | 追加時 | 解除時 |
|---|---|---|
| アイコン | `star.fill` | `star.slash` |
| 文言キー | `toast.favorite.added` | `toast.favorite.removed` |

- 位置: ナビゲーションバーの直下。`ZStack(alignment: .top)` で本体コンテンツに**重ねる**。通常フローに差し込むと換算カードが押し下げられて画面が揺れるため
- 表示時間: 2.0 秒。定数は `AppConstants.Timing` に `favoriteToastSeconds` として追加する（マジックナンバーを置かない既存規約に従う）
- アニメーション: `.move(edge: .top)` + `.opacity` の `transition`、`withAnimation(.snappy)`
- 連続タップ: 新しいトーストが古いものを差し替える。積み上げない・重ねない。差し替え時はタイマーもやり直す

## 2. 見た目

`offlineBanner`（`ConvertScreen.swift`）に合わせる:

- 角丸 8pt の `RoundedRectangle`
- 背景 `Color.kanvertaAmber.opacity(0.1)`、境界線 `Color.kanvertaAmber.opacity(0.3)` を 0.5pt
- アイコンとテキストは `.caption`、色は `Color.kanvertaAmber`
- 水平 12pt / 垂直 8pt のパディング

新しい色・角丸半径・フォントサイズは導入しない。

## 3. 構造

| ユニット | 責務 | 状態 |
|---|---|---|
| `ToastView`（新規・`Views/Shared/ToastView.swift`） | アイコン名とテキストを受け取って描画するだけ | 持たない |
| `ConvertScreen`（改修） | `@State private var favoriteToast: FavoriteToast?` を持ち、`performFavoriteToggle()` の返り値で設定。`.task(id:)` で自動消去 | 持つ |

`FavoriteToast` は `ConvertScreen` 内の小さな enum（`case added` / `case removed`）とし、アイコン名とローカライズ済み文言を自分で返す。表示のたびに再アニメーションさせるため `Identifiable` にし、`id` は発火ごとに変わる値（`UUID`）を持たせる。

自動消去は `.task(id: favoriteToast?.id)` で `try? await Task.sleep(for: .seconds(...))` の後に `favoriteToast = nil`。id が変われば前のタスクは自動キャンセルされるので、連続タップで古いタイマーが新しい表示を消す事故が起きない。`Task.sleep` のキャンセルは `try?` で握り潰してよい（キャンセル時は消去処理自体が不要なため）。

## 4. アクセシビリティ

トーストは `accessibilityHidden(true)` にする。★自身のラベルが「お気に入りに登録／削除」と状態を伝えており、トーストを読ませると VoiceOver で同じ情報が二重にアナウンスされるため。視覚的な確認手段を増やすのが目的で、聴覚的な情報は既に足りている。

## 5. ローカライズ

8言語すべてに2キーを追加する。

- `toast.favorite.added`（例: お気に入りに追加しました）
- `toast.favorite.removed`（例: お気に入りから削除しました）

## 6. テスト

表示ロジックは `ConvertScreen` の private state に閉じているためユニットテストが効かない。UI テストを1本追加する（`KanvertaUITests`）:

- ★をタップ → 追加または削除の文言が表示される
- 2秒 + 余裕を待つと文言が消える

トグル自体の正しさは既存の `FavoritesStoreTests` が担保しているので、UI テストはトーストの出現と消滅のみを見る。

## スコープ外

- トーストの汎用化（他の操作への展開）。今回は★専用に閉じる
- スワイプで消す、タップで消す等の操作
- 「元に戻す」ボタン
