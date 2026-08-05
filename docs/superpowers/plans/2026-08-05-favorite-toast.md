# ★タップ時のトースト表示 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** ★をタップしたとき「お気に入りに追加しました／削除しました」をナビゲーションバー直下に2秒だけ表示する。

**Architecture:** 表示専用の `ToastView` を新設し、`ConvertScreen` が `@State` で現在のトーストを持つ。`GeometryReader` の中身を `ZStack(alignment: .top)` で包んでトーストを重ね、換算カードを押し下げない。自動消去は `.task(id:)` にトーストの `id` を渡し、差し替え時に前のタイマーが自動キャンセルされる形にする。

**Tech Stack:** SwiftUI / XCTest（UIテスト）。仕様書: `docs/superpowers/specs/2026-08-05-favorite-toast-design.md`

## Global Constraints

- 新規 UI 文字列は 8言語すべて（en, ja, zh-Hans, ko, es, fr, de, pt-BR）の `Localizable.strings` に追加する
- 新規ファイル追加後は `xcodegen generate` を実行し、`Kanverta.xcodeproj` をコミットに含める
- マジックナンバーは `AppConstants` に置く（表示時間は `AppConstants.Timing.favoriteToastSeconds`）
- 見た目は既存の `offlineBanner`（`ConvertScreen.swift:534`）に合わせる。新しい色・角丸半径・フォントサイズを導入しない
- ユニットテストコマンド: `cd /Users/kugeraihikaru/アプリ/app2/Kanverta && xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:KanvertaTests 2>&1 | grep -E "error:|Executed|TEST" | tail -5`
- テスト結果の報告には実際の `Executed N tests, with M failures` と `TEST SUCCEEDED/FAILED` を含めること。「ビルド成功」「exit code 0」は証跡として認めない
- シミュレータが不調（`Early unexpected exit` / `Unable to find a device matching` / ハング）なら `killall -9 com.apple.CoreSimulatorService` して5秒待ち、1回だけ再試行する
- 作業ブランチ: `feature/favorite-toast`（`fix/favorites-reseed-and-empty-layout` から分岐。Task 1 Step 0 で作成）
- コミットメッセージは日本語 + conventional prefix、末尾に `Co-Authored-By: Claude Fable 5 <noreply@anthropic.com>`

---

### Task 1: ToastView と文言

**Files:**
- Create: `Kanverta/Views/Shared/ToastView.swift`
- Modify: `Kanverta/Resources/{en,ja,zh-Hans,ko,es,fr,de,pt-BR}.lproj/Localizable.strings`
- Modify: `Kanverta/Utilities/Constants.swift`（`enum Timing`、48-52行目）

**Interfaces:**
- Produces: `ToastView(icon: String, message: String)` — SF Symbol 名と表示文字列を受け取る表示専用ビュー。Task 2 が使う。`AppConstants.Timing.favoriteToastSeconds`（`TimeInterval` = 2.0）も Task 2 が使う。

- [ ] **Step 0: ブランチ作成**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && git switch -c feature/favorite-toast
```

- [ ] **Step 1: 8言語に文言を追加する**

各 `Localizable.strings` の `accessibility.` キー群の直前（`/* 通貨検索 */` などのセクション境界でよい。既存の並びを壊さない位置）に、次の2キーを追加する。

en:
```
"toast.favorite.added" = "Added to favorites";
"toast.favorite.removed" = "Removed from favorites";
```

ja:
```
"toast.favorite.added" = "お気に入りに追加しました";
"toast.favorite.removed" = "お気に入りから削除しました";
```

zh-Hans:
```
"toast.favorite.added" = "已添加到收藏";
"toast.favorite.removed" = "已从收藏中移除";
```

ko:
```
"toast.favorite.added" = "즐겨찾기에 추가했습니다";
"toast.favorite.removed" = "즐겨찾기에서 삭제했습니다";
```

es:
```
"toast.favorite.added" = "Añadido a favoritos";
"toast.favorite.removed" = "Quitado de favoritos";
```

fr:
```
"toast.favorite.added" = "Ajouté aux favoris";
"toast.favorite.removed" = "Retiré des favoris";
```

de:
```
"toast.favorite.added" = "Zu Favoriten hinzugefügt";
"toast.favorite.removed" = "Aus Favoriten entfernt";
```

pt-BR:
```
"toast.favorite.added" = "Adicionado aos favoritos";
"toast.favorite.removed" = "Removido dos favoritos";
```

検証:

```bash
plutil -lint Kanverta/Resources/*.lproj/Localizable.strings
grep -c "toast.favorite.added" Kanverta/Resources/*.lproj/Localizable.strings | grep -c ":1"
grep -c "toast.favorite.removed" Kanverta/Resources/*.lproj/Localizable.strings | grep -c ":1"
```

期待: 全ファイル `OK`、2つ目と3つ目のコマンドがどちらも `8`。

- [ ] **Step 2: 表示時間の定数を追加する**

`Kanverta/Utilities/Constants.swift` の `enum Timing`（48行目付近）を次にする:

```swift
    enum Timing {
        static let conversionDebounceMilliseconds = 300
        static let backgroundRefreshIntervalSeconds: TimeInterval = 3600
        static let weeklyDownsampleDays = 7
        /// ★タップ後のトーストが出ている時間
        static let favoriteToastSeconds: TimeInterval = 2.0
    }
```

- [ ] **Step 3: ToastView を作る**

`Kanverta/Views/Shared/ToastView.swift` を新規作成:

```swift
import SwiftUI

/// 操作結果を数秒だけ知らせる帯。表示専用で、いつ出すか・いつ消すかは
/// 呼び出し側が決める。見た目は ConvertScreen の offlineBanner に合わせて
/// あり、新しい色や角丸を持ち込まない。
struct ToastView: View {
    let icon: String
    let message: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption)
            Text(message)
                .font(.caption.weight(.medium))
        }
        .foregroundStyle(Color.kanvertaAmber)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.kanvertaAmber.opacity(0.1))
                .strokeBorder(Color.kanvertaAmber.opacity(0.3), lineWidth: 0.5)
        )
    }
}

#Preview {
    ToastView(icon: "star.fill", message: "お気に入りに追加しました")
}
```

- [ ] **Step 4: ビルドと既存テストが通ることを確認**

```bash
xcodegen generate
```

その後 Global Constraints のユニットテストコマンドを実行。
期待: `Executed 477 tests, with 0 failures` と `** TEST SUCCEEDED **`（このタスクは新しい部品を足すだけなので、既存スイートの無回帰が合格条件）。

- [ ] **Step 5: コミット**

```bash
git add Kanverta/Views/Shared/ToastView.swift Kanverta/Utilities/Constants.swift Kanverta/Resources Kanverta.xcodeproj
git commit -m "feat: 操作結果を知らせる ToastView と文言を追加"
```

---

### Task 2: ★タップでトーストを出す

**Files:**
- Modify: `Kanverta/Views/Convert/ConvertScreen.swift`
  - `ConvertContent` の `@State` 群（45-53行目付近）
  - `body` の `GeometryReader` 内（56-93行目付近）
  - `performFavoriteToggle()`（265行目付近）
  - 型定義をファイル末尾に追加

**Interfaces:**
- Consumes: Task 1 の `ToastView(icon:message:)` と `AppConstants.Timing.favoriteToastSeconds`
- Produces: なし（Task 3 は UI テストのみ）

- [ ] **Step 1: トーストの種類を表す型を追加する**

`ConvertScreen.swift` のファイル末尾（`ConvertContent` struct の外、`#Preview` があればその前）に追加:

```swift
// MARK: - Favorite Toast

/// ★タップの結果表示。`id` は発火ごとに変わるので、同じ種類を連続で
/// 出しても `.task(id:)` が張り直され、表示時間がその都度リセットされる。
private struct FavoriteToast: Identifiable {
    enum Kind {
        case added
        case removed
    }

    let id = UUID()
    let kind: Kind

    var icon: String {
        switch kind {
        case .added: "star.fill"
        case .removed: "star.slash"
        }
    }

    var message: String {
        switch kind {
        case .added: String(localized: "toast.favorite.added")
        case .removed: String(localized: "toast.favorite.removed")
        }
    }
}
```

- [ ] **Step 2: 状態を追加する**

`ConvertContent` の `@State` 群（`longPressFired` の隣）に追加:

```swift
    @State private var favoriteToast: FavoriteToast?
```

- [ ] **Step 3: トーストを重ねて表示する**

`body` の `GeometryReader { geo in ... }` の中身を `ZStack(alignment: .top)` で包む。現在この形になっている:

```swift
            GeometryReader { geo in
                let compact = geo.size.height < 700
                // （長いコメント。消さないこと）
                VStack(spacing: 0) {
                    ...
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 4)
            }
```

これを次にする（`let compact` と既存のコメントはそのまま残し、`VStack` を `ZStack` の中へ移す。`.padding` は `VStack` に付いたまま）:

```swift
            GeometryReader { geo in
                let compact = geo.size.height < 700
                // （長いコメント。消さないこと）
                ZStack(alignment: .top) {
                    VStack(spacing: 0) {
                        ...
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 4)

                    // 通常フローに入れると換算カードが押し下げられて画面が
                    // 揺れるので、重ねて出す。
                    if let toast = favoriteToast {
                        ToastView(icon: toast.icon, message: toast.message)
                            .padding(.top, 8)
                            .transition(.move(edge: .top).combined(with: .opacity))
                            .accessibilityHidden(true)
                    }
                }
            }
```

`accessibilityHidden(true)` は必須。★自身のラベルが既に「お気に入りに登録／削除」と状態を伝えているので、これを読ませると VoiceOver で同じ情報が二重に流れる。

- [ ] **Step 4: 自動消去を付ける**

Step 3 の `ZStack` に付ける（`GeometryReader` ではなく `ZStack` に付けること。`GeometryReader` に付けても動くが、消去対象の状態と同じ階層に置くほうが読み手に追いやすい）:

```swift
                .task(id: favoriteToast?.id) {
                    guard favoriteToast != nil else { return }
                    // id が変われば前のタスクは自動でキャンセルされるので、
                    // 連続タップで古いタイマーが新しい表示を消すことはない。
                    try? await Task.sleep(for: .seconds(AppConstants.Timing.favoriteToastSeconds))
                    guard !Task.isCancelled else { return }
                    withAnimation(.snappy) { favoriteToast = nil }
                }
```

- [ ] **Step 5: タップ時にトーストを立てる**

`performFavoriteToggle()`（265行目付近）を次にする:

```swift
    private func performFavoriteToggle() {
        let nowFavorited = FavoritesStore(modelContext: modelContext).toggle(
            from: viewModel.fromCurrency,
            to: viewModel.toCurrency
        )
        if nowFavorited {
            HapticManager.notification(.success)
        } else {
            HapticManager.impact(.medium)
        }
        withAnimation(.snappy) {
            favoriteToast = FavoriteToast(kind: nowFavorited ? .added : .removed)
        }
    }
```

長押しの経路（`showFavorites = true`）には何も足さない。登録操作をしていないのでトーストは出さない。

- [ ] **Step 6: ビルドと既存テストが通ることを確認**

Global Constraints のユニットテストコマンド。
期待: `Executed 477 tests, with 0 failures` / `** TEST SUCCEEDED **`。

- [ ] **Step 7: コミット**

```bash
git add Kanverta/Views/Convert/ConvertScreen.swift
git commit -m "feat: ★タップ時にお気に入りの追加/削除をトーストで知らせる"
```

---

### Task 3: UIテストで出現と消滅を固定する

**Files:**
- Modify: `KanvertaUITests/KanvertaUITests.swift`（ファイル末尾に追加）

**Interfaces:**
- Consumes: Task 1 の文言キー、Task 2 の表示ロジック、既存の `accessibilityIdentifier("favoriteToggleButton")`

- [ ] **Step 1: テストを書く**

`KanvertaUITests/KanvertaUITests.swift` の末尾に追加:

```swift
// MARK: - お気に入りトースト

/// ★タップでトーストが出て、放っておくと消えることを固定する。
/// トグルの正しさ自体は FavoritesStoreTests が見ているので、ここは
/// 「出る」「消える」だけを見る。
final class FavoriteToastUITests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += [
            "-hasCompletedOnboarding", "YES",
            "-AppleLanguages", "(ja)",
        ]
        app.launch()
        _ = app.buttons["numpad.1"].waitForExistence(timeout: 5)
    }

    func testToastAppearsThenDisappearsAfterTap() {
        let star = app.buttons["favoriteToggleButton"]
        XCTAssertTrue(star.waitForExistence(timeout: 3))

        // タップ後にどちらの文言が出るかは、いま登録済みかどうかで決まる。
        // ★のアクセシビリティラベルが現在の状態を持っているので、
        // タップする前に期待値を確定させる（出てから選ぶと、まだ何も
        // 出ていない瞬間に誤った方を掴んで待ち続けることになる）。
        let willAdd = star.label == "お気に入りに登録"
        let expectedMessage = willAdd
            ? "お気に入りに追加しました"
            : "お気に入りから削除しました"

        star.tap()

        let toast = app.staticTexts[expectedMessage]
        XCTAssertTrue(toast.waitForExistence(timeout: 3), "タップ直後にトーストが出る")

        let gone = expectation(
            for: NSPredicate(format: "exists == false"),
            evaluatedWith: toast
        )
        wait(for: [gone], timeout: 6)
    }
}
```

- [ ] **Step 2: テストが通ることを確認**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:KanvertaUITests/FavoriteToastUITests 2>&1 | grep -E "error:|Test Case|Executed|TEST" | tail -8
```

期待: `Test Case ... passed` と `** TEST SUCCEEDED **`。

落ちる場合、まず `app.staticTexts` ではなく `app.otherElements` に出ていないかを疑う。`ToastView` は `HStack` なので通常は `staticTexts` に文言が現れるが、要素の合成のされ方は SwiftUI のバージョンで変わりうる。その場合は `app.descendants(matching: .any).matching(identifier:)` ではなく、`ToastView` の `Text` に `.accessibilityIdentifier("favoriteToast")` を足し（`accessibilityHidden(true)` は VoiceOver 向けの設定で、XCUITest からは見えるので併用できる）、テスト側もその identifier で引く形に変える。**この場合は Task 1 の ToastView も変更する必要があるので、変更したファイルを両方コミットに含めること。**

- [ ] **Step 3: コミット**

```bash
git add KanvertaUITests/KanvertaUITests.swift
git commit -m "test: ★トーストの出現と自動消滅を固定する"
```

---

### Task 4: 統合確認

**Files:** なし（検証のみ）

- [ ] **Step 1: フルスイートを実行**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:KanvertaTests 2>&1 | grep -E "error:|Executed|TEST" | tail -5
```

期待: `Executed 477 tests, with 0 failures` / `** TEST SUCCEEDED **`。

- [ ] **Step 2: シミュレータで目視確認しスクリーンショットを撮る**

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta
xcodebuild -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 16' -configuration Debug build 2>&1 | tail -2
APP=$(find ~/Library/Developer/Xcode/DerivedData -name "Kanverta.app" -path "*Debug-iphonesimulator*" | head -1)
xcrun simctl install "iPhone 16" "$APP"
xcrun simctl launch "iPhone 16" com.kanverta.app
```

確認内容:
1. ★をタップ → ナビゲーションバーの直下にトーストが降りてくる
2. 換算カードが押し下げられていない（トーストが出ても金額の位置が動かない）
3. 約2秒で消える
4. 連続で2回タップ → トーストが重ならず、2回目の表示から数え直して消える
5. ★を長押し → 一覧が開くが**トーストは出ない**

- [ ] **Step 3: 実機確認の準備（ユーザーへ引き渡し）**

実機ビルド・インストールはユーザーの確認フェーズで行う。触覚フィードバックとアニメーションの体感はシミュレータで判断できないため、実機確認項目として明記して引き渡す。
