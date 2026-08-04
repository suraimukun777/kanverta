# お気に入り★の再設計 — 設計仕様

**日付**: 2026-08-04
**状態**: ユーザー承認済みの設計をもとに作成

## 背景と問題

ツールバーの★ボタン（`star.fill`・アンバー）は「お気に入り一覧を開く」ボタンだが、塗りつぶしの星は一般に「今表示している対象をお気に入り化するトグル」に見える。実際にユーザー自身が「今の換算ペアをお気に入りにするボタンだと勘違いしそう」と指摘した。

この誤解を逆手に取り、**★を本当に「今のペアの登録トグル」にする**。一覧への導線は履歴シートのタブと★長押しの二本立てにする。

## 決定事項

1. **★ボタン = 今のペアの登録トグル**（ConvertScreen ツールバー左）
2. **履歴シートに「履歴 | お気に入り」セグメント**を追加し、一覧はそこへ移す
3. **★長押し**でお気に入りタブを直接開く（ショートカット）
4. 単独の FavoritesSheet は廃止し、一覧実装は 1 つに統一する

## 1. ★トグルの仕様

- 表示: 現在の `fromCurrency → toCurrency` ペアが登録済みなら `star.fill`（`Color.kanvertaAmber`）、未登録なら `star`（縁取り、同色）。判定は `@Query` で `FavoriteConversion` を監視し、`categoryKey == "currency" && fromUnitSymbol == from && toUnitSymbol == to` の存在で決める（SwiftUI の再評価に任せ、手動更新はしない）
- タップ（登録時）: `displayOrder = 既存最大 + 1` で insert。ハプティクス（`HapticManager`）+ アイコンのバウンス（`symbolEffect`）。トーストは作らない
- タップ（解除時）: **同一ペアの重複登録もまとめて全削除**（「+」シートから重複追加されている可能性があるため）。ハプティクスは登録時と種類を変える
- 方向は区別する（USD→JPY と JPY→USD は別のお気に入り）。既存データの意味論と同じ
- 変更後は必ずウィジェット同期（`syncFavoritesToWidget` 相当）を実行する
- 長押し: お気に入りタブを選択した状態で履歴シートを開く。**長押しが成立したらタップ（トグル）は発火しない**こと
- VoiceOver: 状態に応じて「お気に入りに登録」/「お気に入りから削除」をラベルにし、長押しで一覧が開くことをヒントで伝える。`accessibilityAction` でも一覧を開けるようにする

## 2. 履歴シートのタブ化

- `HistorySheet` の `NavigationStack` 直下にセグメント `Picker`（`.segmented`）を置く: 「履歴」（既存 `nav.history`）/「お気に入り」（既存 `nav.favorites`）
- お気に入りタブの内容は現 `FavoritesSheet` の一覧・「+」追加（`AddFavoritePairSheet`）・並べ替え・スワイプ削除・全削除・空状態をそのまま移植する。機能の追加も削除もしない
- `HistorySheet` は初期タブを引数（例: `initialTab`）で受け取る。時計アイコンからは履歴タブ、★長押しからはお気に入りタブで開く
- お気に入り行のタップで従来どおりそのペアを適用してシートを閉じる
- ツールバー右上の操作（全削除等）は選択中のタブに応じたものを出す

## 3. コンポーネント構成

| ユニット | 責務 | 依存 |
|---|---|---|
| `FavoritesStore`（新規・`Utilities/` or `Services/`） | `isFavorite(from:to:)` / `add(from:to:)` / `removeAll(from:to:)` / `toggle(from:to:)`、およびウィジェット同期。`ModelContext` を受け取る `@MainActor` の小さな型 | SwiftData, WidgetDataService |
| `FavoritesListView`（`FavoritesSheet` から抽出） | 一覧・追加・並べ替え・削除・空状態の表示 | FavoritesStore, SwiftData |
| `HistorySheet`（改修） | セグメントで履歴/お気に入りを切替。初期タブ指定を受ける | FavoritesListView |
| `ConvertScreen`（改修） | ★トグルの表示・タップ・長押し。`showFavorites` は「お気に入りタブで履歴シートを開く」に読み替え | FavoritesStore |

`FavoritesSheet.swift` の private だった `addFavorite` / `clearAll` / `syncFavoritesToWidget` は `FavoritesStore` に移す。挙動は変えない（`displayOrder` の採番規則、同期の内容とも現状維持）。

ファイルの扱い: `FavoritesSheet.swift` は一覧部分を残して `FavoritesListView.swift` にリネームし、単独シートのラッパー（`NavigationStack` + 閉じるボタン）は削除する。`AddFavoritePairSheet` は同ファイル内にそのまま残す。

## 4. ローカライズ（8言語すべて）

新規キー:
- `accessibility.favoriteToggle.add`（例: お気に入りに登録）
- `accessibility.favoriteToggle.remove`（例: お気に入りから削除）
- `accessibility.favoriteToggle.hint`（例: 長押しで一覧を表示）

タブ名は既存 `nav.history` / `nav.favorites` を再利用し、新規追加しない。

## 5. エラー処理・エッジケース

- SwiftData の insert/delete/fetch は既存規約どおり `do/catch` + `Logger` でエラーログ（無言の失敗を作らない）
- 暗号通貨・貴金属ペアも通常通貨と同じ扱い（既存お気に入りと同じ `categoryKey: "currency"`）
- お気に入り 0 件で★長押し → 空状態（既存の `star.slash` 表示）が出るだけでよい
- ペア切替・スワップ直後の★表示は `@Query` + 通貨プロパティの再評価で自動追従する

## 6. テスト

`FavoritesStoreTests`（新規、インメモリ `ModelContainer`）:
- `add` が `categoryKey/from/to/displayOrder` を正しく設定する
- `displayOrder` が既存最大 + 1 になる
- `removeAll` が重複を含め同一ペアを全削除し、他のペアは残す
- `toggle` が未登録→登録、登録→解除を返り値含め正しく行う
- `isFavorite` が方向を区別する

ウィジェット同期は App Group の UserDefaults への書き込みが実測できる場合のみアサートし、できなければデータ層のテストに留める。UI テストは今回追加しない（トグルのロジックは FavoritesStore で検証できるため）。

## スコープ外

- お気に入りの双方向マッチ（USD→JPY 登録時に JPY→USD も★にする）
- トースト等の新規フィードバック UI
- FavoritesSheet 時代の見た目の変更（タブへの移植は現状維持で行う）
