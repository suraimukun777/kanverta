# レビュー指摘の修正計画

**元レビュー:** `.superpowers/sdd/final-review.md`（Important 4件 / Minor 10件、Critical なし）
**対象ブランチ:** `feature/conversion-state-persistence`
**方針:** 全14件を対応してからマージする

## Global Constraints

- Swift 5.9 / iOS 17.0 / SwiftUI / SwiftData。テストは **XCTest**、`@testable import Kanverta`
- ローカライズ変更は **8言語すべて**（`en`, `ja`, `zh-Hans`, `ko`, `es`, `fr`, `de`, `pt-BR`）
- **合格基準: 372件すべて通ること（失敗0）。** このブランチで初めて全緑になった状態を維持する
- `xcodebuild` は1回2〜5分かかる。`-only-testing:KanvertaTests` で UI テストを除外する

```bash
cd /Users/kugeraihikaru/アプリ/app2/Kanverta && \
xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KanvertaTests 2>&1 | tail -30
```

---

## Group A — ConvertViewModel の状態と並行性

### A1（I1）通貨を変えるとレート表示が消える

**現象**: `convert()` の早期リターンが `rate = nil` を代入するため、金額が空のまま通貨を変えるとレート行が画面から消える。`fetchInitialRate()` は `.task` で1度しか走らないので、その画面にいる限り復帰しない。GPS バナーの「切り替える」がこの経路に直行する。

**設計**: 金額を伴わないレート専用取得を切り出し、早期リターンではそれを呼ぶ。`fetchInitialRate()` はその上に「まだレートが無いときだけ」というガードを載せた薄いラッパにする。

`Kanverta/ViewModels/ConvertViewModel.swift`:

```swift
    /// Fetches the rate for the current pair without requiring an input amount.
    ///
    /// Changing the pair with an empty amount must still show the new pair's
    /// rate — clearing it would blank the rate line until the user types.
    func refreshRate() async {
        if fromCurrency == toCurrency {
            rate = 1.0
            isLoading = false
            return
        }
        isLoading = true
        do {
            let rates = try await service.fetchLatestRates(base: fromCurrency)
            if let r = rates[toCurrency], r.isFinite, r > 0 {
                rate = r
                isOffline = service.isOffline
                lastUpdated = service.lastUpdated
            }
        } catch {
            logger.error("Rate refresh failed: \(error.localizedDescription)")
        }
        isLoading = false
    }

    /// Fetches the rate on launch without requiring user input.
    func fetchInitialRate() async {
        guard rate == nil else { return }
        await refreshRate()
    }
```

`convert()` の早期リターンを置き換え:

```swift
        guard let amount = Double(text), amount > 0 else {
            convertedAmount = nil
            await refreshRate()
            return
        }
```

**既存テストへの影響（必ず更新すること）**: `testConvertWithEmptyInput` / `testConvertWithZeroAmount` / `testConvertWithNegativeAmount`（`ConvertViewModelTests.swift:108-131`）は `XCTAssertNil(vm.rate)` を持つ。新仕様では「変換結果は無いが、ペアのレートは表示される」が正しい。3件とも `MockCurrencyService` を注入する形に書き換え、`convertedAmount` が nil であることと、`rate` がモックの値になることを検証する。**ネットワークに出ないこと。**

**新規テスト**:

```swift
    func testChangingCurrencyWithEmptyInputKeepsRateVisible() async throws {
        let sut = ConvertViewModel(
            service: MockCurrencyService(rates: ["EUR": 0.9, "GBP": 0.8]),
            stateStore: InMemoryConversionStateStore(
                lastCurrencyPair: CurrencyPair(from: "USD", to: "EUR")
            )
        )
        await sut.fetchInitialRate()
        XCTAssertEqual(sut.rate, 0.9)

        sut.toCurrency = "GBP"
        try await Task.sleep(for: .milliseconds(AppConstants.Timing.conversionDebounceMilliseconds * 2))

        XCTAssertEqual(sut.rate, 0.8, "通貨を変えたらレート行は消えず新しいペアのレートになる")
        XCTAssertNil(sut.convertedAmount)
    }
```

`MockCurrencyService` は `fromCurrency` を base にした辞書を返す必要がある。既存の実装（`KanvertaTests/Mocks/CurrencyServiceMocks.swift`）を読み、必要なら複数ペアを返せるよう拡張する。

### A2（I2）await 後のキャンセル確認と、結果のペア取り違え

`ConvertViewModel.swift` の `convert()`。`await service.convert(...)` から戻った直後に:

```swift
            guard !Task.isCancelled else { return }
```

を置く。さらに `autoSaveToHistory` と `WidgetDataService.saveConversion` がインスタンスプロパティ `fromCurrency` / `toCurrency` を読み直しているのをやめ、`result` が持つ通貨コードを使う。`CurrencyConversionResult` の実際のプロパティ名を確認してから書くこと。

これにより「await 中にユーザーが通貨を変えると、新しいペアのラベルで古い結果が履歴とウィジェットに記録される」が消える。

**テスト**: `MockCurrencyService` に遅延を仕込めるようにし、await 中に `toCurrency` を変えてから、履歴に書かれたペアが結果と整合することを検証する。遅延の実現が難しければ、最低限「キャンセル後に状態が書き換わらない」ことを検証する。

### A3（M9）復元したペアの存在検証

`restoreCurrencyPair()` はストアの文字列をそのまま採用している。将来 `CurrencyData.json` から通貨コードが1つ消えると、それを保存していたユーザーは毎起動で解決不能なペアを復元し続け、自力で抜けられない。

`CurrencyService.currencyByCode`（`CurrencyService.swift:495` 付近、実際の名前を確認すること）に両コードが存在するか確認し、片方でも無ければ地域由来の既定にフォールバックする。

**テスト**: 存在しない通貨コード（例 `"XXX"`）を保存したストアから復元すると、地域由来の既定になること。

### A4（M4）同一通貨ペアを黙って保存しない件

`persistCurrencyPair()` の `guard fromCurrency != toCurrency else { return }` は安全側だが無言。`logger.debug` で1行残し、なぜ保存しないかをコメントで書く。挙動は変えない。

### A5（M2）地域フォールバックのテスト用シーム

`restoreCurrencyPair()` が `Locale.current.region` を直接読んでいるため、「JP 端末なら USD→JPY」「US 端末なら EUR→USD」を直接検証できない。region を引数に取る内部メソッドに切り出し、既定引数で `Locale.current.region?.identifier ?? "US"` を渡す形にする。

**テスト**: region を明示注入して2ケース（JP / US）を検証する。既存の `testFallsBackToRegionWhenStoreIsEmpty` は実装と同じ式で期待値を組み立てていたので、この直接検証に置き換える。

---

## Group B — View と LocationService

### B1（I4）compact レイアウトでバナーがテンキーを押し出すリスク

`ConvertScreen.swift` の `GeometryReader` 内 `VStack` には `ScrollView` が無く、`NumberPadView` の高さは `@ScaledMetric` 固定。柔軟なのは `Spacer(minLength: 0)` だけ。

**まず実測する**: iPhone SE (3rd generation) のシミュレータを作成し、Dynamic Type を大きめにして、提案バナーが出ている状態でテンキー最下段（`0` / `.` / `⌫`）が可視領域に収まるか確認する。

```bash
xcrun simctl list devicetypes | grep -i "SE"
xcrun simctl create "iPhone SE test" <device-type-id> com.apple.CoreSimulator.SimRuntime.iOS-18-6
```

**収まっていれば**: 実測結果をレポートに書いて完了。コード変更なし。

**はみ出していれば**: バナーを `VStack` の一員ではなく `safeAreaInset(edge: .top)` か `overlay` として重ね、レイアウト計算から外す。`compact` 時だけ非表示にする案は、SE ユーザーだけ機能が使えなくなるので採らない。

スクリーンショットを撮り、レポートに判断根拠として添付すること。

### B2（M5）起動直後にタブを移動すると提案を取りこぼす

`LocationService` は lazy singleton でワンショット検出。`ConvertScreen` の `.onChange(of: detectedCurrencyCode)` は「View が生きている間の変化」しか拾わない。起動直後にトラベルタブへ行き、GPS 解決後に換算タブへ戻ると、値は確定済みなので onChange が発火せずバナーが出ない。

`ConvertScreen` の `.task` 内で、`locationService` の現在値を一度評価する処理を追加する（`onChange` はそのまま残す）。`evaluateGPSDetection` は同一国で二重に提案しないので、重複呼び出しは安全。

### B3（M6）country と currency を1つの値で公開する

`LocationService` が `detectedCountryCode` と `detectedCurrencyCode` を別プロパティで公開しているため、`ConvertScreen` 側の guard が代入順序に依存している。`CurrencyPair` を1キーにまとめたのと同じ理由で、`(country, currency)` を1つの値にする。

```swift
struct DetectedLocation: Equatable {
    let countryCode: String
    let currencyCode: String
}
```

`LocationServiceProtocol` を更新し、`detectedCountryCode` / `detectedCurrencyCode` の2プロパティを `detectedLocation: DetectedLocation?` に置き換える。`ConvertScreen` の GPS インジケータ（`gpsIndicator`）と onChange の両方が影響を受けるので、両方直すこと。

---

## Group C — テスト・ドキュメント

### C1（I3）生きているパーサにテストが無い

`CameraFullScreenView.parseNumber`（`:72-101` 付近）は US 記法（`1,234.56`）と EU 記法（`1.234,56`）を最後のカンマ／ドット位置で判別するロジックを持つが、View の `private func` でテスト不能。

`NumberFormattingHelper` にテスト可能な static メソッドとして切り出し、`CameraFullScreenView` はそれを呼ぶ。削除された `OCRServiceTests` / `OCRServiceExtendedTests` の US/EU 数値解析ケースを移植する（git 履歴から取れる: `git show c408e4f^:KanvertaTests/Services/OCRServiceExtendedTests.swift`）。

**通貨・単位検出のテストは移植しない** — その機能は DataScanner が担っており、`parseNumber` には無い。移植するのは数値解析のケースのみ。

**実施結果（`.superpowers/sdd/fix-group-c-report.md` に詳細）**: 移植中に `parseNumber` の既存バグを2件発見した。`"1,234,567"`（コンマ3グループ以上・小数点なし）と `"1.234.567"`（ドットのみのグループ化・小数点なし）が、期待値ではなく `nil` を返す。コンマのみ分岐の曖昧判定が「桁区切りグループは1個だけ」を前提にしているため。実機の DataScanner 経路では、100万以上・小数点なしの価格タップが無言で失敗する実害がある。挙動保存の制約により**未修正**。特性テスト（`testParseNumberKnownBug*`、`NumberFormattingHelperTests.swift`）で現状を記録済み。**次ラウンドで対応すること。**

### C2（M3）テスト名が実際より広い保証を匂わせる

`testAmountChangeDoesNotTouchStoredPair` は `inputAmount =`（非バッチ経路）しか叩いていないが、名前は `batchUpdate(amount:)` も含むように読める。`batchUpdate(amount:)` 経路のケースを追加するか、名前を実態に合わせる。

冗長書き込み自体は無害という結論はレビュアーも同意しているので、挙動は変えない。

### C3（M7）ストアの setter が getter と非対称

`ConversionStateStore.swift` の getter は `from != to` を弾くが setter は無検証。同一ペアの set を無視するか、少なくともコメントで非対称の理由を書く。挙動を変える場合は `ConversionStateStoreTests` にケースを追加する。

### C4（M1）仕様の誤った記述を訂正

`docs/superpowers/specs/2026-07-25-conversion-state-persistence-design.md:85` は今も「Swift のプロパティオブザーバは `init` 内の代入では発火しない」と書いている。これは `init` 内の**直接代入**にのみ当てはまり、`init` から呼んだメソッド内の代入では発火する（実装中に反証済み、commit `4b81ee5`）。

逸脱1・2と同じ形式で、逸脱3として仕様と計画の両方に追記する。

**実施時に判明した齟齬**: 逸脱1（`CurrencyPair` 1キー化）は実は仕様には記録されていなかった — 計画（`2026-07-25-conversion-state-persistence.md:13`）にはブロッククォートで記録されているが、仕様 §5.1 は今も旧2キー方式のプロトコル定義（`lastFromCurrency` / `lastToCurrency`）のままで未更新。逸脱2（`fromCurrency` ガード）は仕様・計画の両方にある。逸脱3は、実際に両方にある逸脱2のスタイルに倣った。**仕様 §5.1 の未更新はスコープ外として今回は放置**、次に仕様を読む人向けの申し送り。

### C5（M8）実機デバッグ署名が未達であることを明記

仕様 §3 のスコープ項目4「実機デバッグ用の署名設定」は、実際にはアーカイブの恒久破損を直しただけで未達。生成後の `project.pbxproj` は今も `ProvisioningStyle = Manual` ×4 で、実機 Debug ビルドは配布証明書を要求する。

仕様に「未達・次ラウンド」と明記し、残件（N9DQ8RB7VC チームの Apple Development 証明書取得、iPhone のデベロッパモード有効化）を書く。

### C6（M10）`region.popular` テスト修正の記録

OCR 後始末コミットで `ServiceTests.swift` の `testCurrencyRegionsHasPopularGroup` を直したことを、計画の「既存テストを触らない」制約に対する明示的な例外として記録する。テスト側のバグ（ローカライズ追随漏れ）であり修正は妥当、という判断を残す。

---

## 完了条件

- 372件以上のテストが**すべて通る**（失敗0）
- B1 の実測結果（スクリーンショット付き）がレポートにある
- 仕様・計画のドキュメントが実装と一致している
