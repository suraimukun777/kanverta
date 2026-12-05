import XCTest

// MARK: - Base

class KanvertaUITestBase: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        // Skip onboarding by setting UserDefaults via launch arguments
        app.launchArguments += ["-hasCompletedOnboarding", "YES"]
        app.launch()

        // Wait for splash screen to dismiss and convert screen to appear
        let numpad1 = app.buttons["numpad.1"]
        _ = numpad1.waitForExistence(timeout: 5)
    }
}

// MARK: - Convert Screen Tests

final class ConvertScreenUITests: KanvertaUITestBase {

    func testAppLaunchShowsConvertScreen() {
        // Verify number pad exists (core convert screen element)
        XCTAssertTrue(app.buttons["numpad.1"].exists, "Number pad should be visible")
        XCTAssertTrue(app.buttons["numpad.5"].exists, "Number pad should be visible")
        XCTAssertTrue(app.buttons["numpad.0"].exists, "Number pad should be visible")
        XCTAssertTrue(app.buttons["numpad.dot"].exists, "Decimal button should be visible")
        XCTAssertTrue(app.buttons["numpad.delete"].exists, "Delete button should be visible")

        // Verify toolbar buttons
        XCTAssertTrue(app.buttons["historyButton"].exists, "History button should be visible")
        XCTAssertTrue(app.buttons["settingsButton"].exists, "Settings button should be visible")
    }

    func testNumberPadInput() {
        let btn1 = app.buttons["numpad.1"]
        let btn2 = app.buttons["numpad.2"]
        let btn3 = app.buttons["numpad.3"]

        guard btn1.waitForExistence(timeout: 3) else {
            XCTFail("Number pad not found")
            return
        }

        btn1.tap()
        btn2.tap()
        btn3.tap()

        // Verify input display shows the entered digits
        let inputDisplay = app.staticTexts["inputDisplay"]
        XCTAssertTrue(inputDisplay.waitForExistence(timeout: 2))
        let label = inputDisplay.label
        XCTAssertTrue(label.contains("123"), "Input should contain '123', got: \(label)")
    }

    func testNumberPadDecimalInput() {
        let btn1 = app.buttons["numpad.1"]
        let btnDot = app.buttons["numpad.dot"]
        let btn5 = app.buttons["numpad.5"]

        guard btn1.waitForExistence(timeout: 3) else {
            XCTFail("Number pad not found")
            return
        }

        btn1.tap()
        btnDot.tap()
        btn5.tap()

        let inputDisplay = app.staticTexts["inputDisplay"]
        XCTAssertTrue(inputDisplay.waitForExistence(timeout: 2))
        let label = inputDisplay.label
        XCTAssertTrue(label.contains("1.5"), "Input should contain '1.5', got: \(label)")
    }

    func testNumberPadBackspace() {
        let btn1 = app.buttons["numpad.1"]
        let btn2 = app.buttons["numpad.2"]
        let btnDel = app.buttons["numpad.delete"]

        guard btn1.waitForExistence(timeout: 3) else {
            XCTFail("Number pad not found")
            return
        }

        btn1.tap()
        btn2.tap()
        btnDel.tap()

        let inputDisplay = app.staticTexts["inputDisplay"]
        XCTAssertTrue(inputDisplay.waitForExistence(timeout: 2))
        // After typing "12" then deleting, should show "1"
        let label = inputDisplay.label
        XCTAssertTrue(label.contains("1"), "Input should contain '1' after backspace, got: \(label)")
        XCTAssertFalse(label.contains("12"), "Input should not contain '12' after backspace")
    }

    /// 1桁目を打つと複数通貨の行が現れる。キーの大きさをその高さから決めていたため、
    /// 打っている途中でキーが動いた（最初のタップが空振りする原因にもなった）。
    func testKeypadDoesNotMoveWhileTyping() {
        let one = app.buttons["numpad.1"]
        XCTAssertTrue(one.waitForExistence(timeout: 5))
        let zero = app.buttons["numpad.0"]
        Thread.sleep(forTimeInterval: 2.0)  // 起動直後の読み込みが落ち着くのを待つ
        app.buttons["numpad.delete"].press(forDuration: 0.8)
        Thread.sleep(forTimeInterval: 1.0)
        let before = zero.frame
        one.tap()
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(zero.frame, before, "1桁目を打ってもキーの位置と大きさは変わらない")
    }

    func testSwapCurrencies() {
        let swapButton = app.buttons["swapButton"]
        XCTAssertTrue(swapButton.waitForExistence(timeout: 5), "Swap button should be visible")
        // Verify tap doesn't crash
        swapButton.tap()
        // Verify UI still functional after swap
        XCTAssertTrue(app.buttons["numpad.1"].exists, "Number pad should still be visible after swap")
    }
}

// MARK: - Navigation Tests

final class NavigationUITests: KanvertaUITestBase {

    /// チャートボタンは上のバー（⭐ の右）にあり、タップでチャートが開く。
    func testChartButtonInToolbarOpensChart() {
        let chart = app.buttons["chartButton"]
        XCTAssertTrue(chart.waitForExistence(timeout: 5))
        chart.tap()
        let chartTitle = app.navigationBars.matching(
            NSPredicate(format: "identifier CONTAINS '/'")
        ).firstMatch
        XCTAssertTrue(chartTitle.waitForExistence(timeout: 5), "通貨ペアのタイトルのチャート画面が開く")
    }

    /// 下のタブは「換算」と「両替チェック」の2つ。起動時は換算。
    func testTabBarHasConvertAndExchangeCheck() {
        XCTAssertTrue(app.buttons["numpad.1"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.tabBars.count, 1)
        XCTAssertEqual(app.tabBars.buttons.count, 2)
    }

    /// ウィジェットをタップしたときのリンクで、そのペアの換算画面になる。
    func testWidgetLinkOpensItsPair() {
        let input = app.staticTexts["inputDisplay"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        // 前回の実行で選ばれたままの通貨にならないよう、今と違う通貨を選ぶ。
        let target = input.label.contains("CHF") ? "GBP" : "CHF"
        app.open(URL(string: "kanverta://convert?from=\(target)&to=KRW")!)
        expectation(for: NSPredicate(format: "label CONTAINS %@", target), evaluatedWith: input)
        waitForExpectations(timeout: 5)
    }

    /// 両替チェックを見ているときにウィジェットをタップしても、換算タブに戻ってそのペアになる。
    func testWidgetLinkFromExchangeCheckReturnsToConvert() {
        XCTAssertTrue(app.buttons["numpad.1"].waitForExistence(timeout: 5))
        let current = app.staticTexts["inputDisplay"].label
        let target = current.contains("CHF") ? "GBP" : "CHF"
        app.tabBars.buttons.element(boundBy: 1).tap()
        XCTAssertTrue(app.textFields["exchange.boardField"].waitForExistence(timeout: 5))

        app.open(URL(string: "kanverta://convert?from=\(target)&to=KRW")!)

        let input = app.staticTexts["inputDisplay"]
        XCTAssertTrue(input.waitForExistence(timeout: 5), "換算タブに戻る")
        expectation(for: NSPredicate(format: "label CONTAINS %@", target), evaluatedWith: input)
        waitForExpectations(timeout: 5)
    }

    func testOpenSettings() {
        let settingsButton = app.buttons["settingsButton"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 3))
        settingsButton.tap()

        // Wait for sheet animation
        sleep(1)

        // Verify some content appeared (settings sheet)
        XCTAssertTrue(app.staticTexts.count > 0, "Settings sheet should show content")
    }

    func testOpenHistory() {
        let historyButton = app.buttons["historyButton"]
        XCTAssertTrue(historyButton.waitForExistence(timeout: 3))
        historyButton.tap()

        // Wait for sheet animation
        sleep(1)

        // Verify some content appeared (history sheet)
        XCTAssertTrue(app.staticTexts.count > 0, "History sheet should show content")
    }
}

// MARK: - Launch Test (original)

final class KanvertaLaunchTests: XCTestCase {
    func testLaunch() throws {
        let app = XCUIApplication()
        app.launch()
    }
}

// MARK: - Formula Input (Task 5 Step 4 の5シナリオ)

/// アプリの言語を日本語に固定して起動する。シナリオ4/5がゼロ除算の
/// 文言そのもので判定するため、実行環境のロケールに依存させない。
final class FormulaInputUITests: XCTestCase {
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
        // 起動直後の3秒はスプラッシュ（ロゴ）が重なっている。下の換算画面は
        // 透明なだけで既にあるので、テンキーは「押せる」と判定されるが、
        // タップはスプラッシュの「タップでスキップ」に吸われて「1」が抜ける
        // （20+35+48 になる）。スプラッシュのアプリ名が消えるまで待つ。
        let splashName = app.staticTexts["Kanverta"]
        let splashGone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: splashName)
        wait(for: [splashGone], timeout: 10)
        let key = app.buttons["numpad.1"]
        let hittable = expectation(for: NSPredicate(format: "hittable == true"), evaluatedWith: key)
        wait(for: [hittable], timeout: 10)
    }

    private func tap(_ keys: String...) {
        for key in keys { app.buttons["numpad.\(key)"].tap() }
    }

    /// バックスペース長押し（0.5秒）の全クリアで次のシナリオへ。
    private func clearInput() {
        app.buttons["numpad.delete"].press(forDuration: 0.8)
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private var divisionByZeroText: XCUIElement {
        app.staticTexts["ゼロで割ることはできません。"]
    }

    private func waitForLabel(_ element: XCUIElement, contains text: String) {
        let found = expectation(
            for: NSPredicate(format: "label CONTAINS %@", text),
            evaluatedWith: element
        )
        wait(for: [found], timeout: 3)
    }

    func testFormulaScenarios() {
        let inputDisplay = app.staticTexts["inputDisplay"]
        let resultDisplay = app.staticTexts["resultDisplay"]

        // 1. 120+35+48 → 大きい欄に式。= を押すまで換算結果は「―」
        tap("1", "2", "0", "add", "3", "5", "add", "4", "8")
        waitForLabel(inputDisplay, contains: "120+35+48")
        Thread.sleep(forTimeInterval: 1.0)  // デバウンス経過後も計算されないこと
        XCTAssertTrue(resultDisplay.label.contains("―"), "= を押すまで換算しない: \(resultDisplay.label)")
        attachScreenshot(named: "scenario1-pending")

        // 2. = → 式が答え 203 に置き換わる
        tap("equals")
        waitForLabel(inputDisplay, contains: "203")
        XCTAssertFalse(inputDisplay.label.contains("+"), inputDisplay.label)
        attachScreenshot(named: "scenario2-committed")

        // 3. 12*3 → 大きい欄の表示は 12×3（* ではない）
        clearInput()
        tap("1", "2", "multiply", "3")
        waitForLabel(inputDisplay, contains: "12×3")
        attachScreenshot(named: "scenario3-multiply")

        // 4. 120/0 = → ゼロ除算の文言が出る
        clearInput()
        tap("1", "2", "0", "divide", "0", "equals")
        XCTAssertTrue(divisionByZeroText.waitForExistence(timeout: 3),
                      "ゼロ除算は8言語対応の文言で表示される")
        attachScreenshot(named: "scenario4-divzero")

        // 5. 120+ で = → エラーは出ず、式はそのまま
        clearInput()
        tap("1", "2", "0", "add", "equals")
        Thread.sleep(forTimeInterval: 1.0)
        XCTAssertFalse(divisionByZeroText.exists, "入力途中はエラーではない")
        XCTAssertTrue(inputDisplay.label.contains("120+"), inputDisplay.label)
        attachScreenshot(named: "scenario5-unfinished")
    }
}

// MARK: - 履歴/お気に入りシートのレイアウト

/// 空状態でセグメントが画面中央に落ちる回帰を防ぐ。
///
/// `List` は自分で高さを埋めるが `EmptyStateView` は必要な分しか取らない。
/// 中身の領域に maxHeight を与えていないと、外側の VStack ごと縮んで
/// 中央寄せされ、セグメントが上端から画面の半分ほど下がって表示される。
final class HistorySheetLayoutUITests: XCTestCase {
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

    func testSegmentStaysAtTopWhenContentIsEmpty() throws {
        app.buttons["historyButton"].tap()

        let segment = app.segmentedControls.firstMatch
        XCTAssertTrue(segment.waitForExistence(timeout: 3), "履歴/お気に入りのセグメントが出る")

        // 空状態が出ている前提の検証。履歴が残っている端末では
        // リストが高さを埋めるので、この回帰は再現しない。
        let emptyState = app.staticTexts["履歴なし"]
        guard emptyState.waitForExistence(timeout: 2) else {
            throw XCTSkip("履歴が残っているため空状態を検証できない")
        }

        let screenHeight = app.windows.firstMatch.frame.height
        XCTAssertLessThan(
            segment.frame.minY, screenHeight * 0.35,
            "空状態でもセグメントは上部に留まること（中央へ落ちていない）"
        )

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "history-empty-layout"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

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

        // 出ている状態を残す。トーストの不具合は「重なって読めない」
        // 「色が薄い」のような見た目の話になりやすく、アサーションでは
        // 捕まらない。
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "favorite-toast-visible"
        attachment.lifetime = .keepAlways
        add(attachment)

        let gone = expectation(
            for: NSPredicate(format: "exists == false"),
            evaluatedWith: toast
        )
        wait(for: [gone], timeout: 6)
    }
}

// MARK: - Exchange Check Tests

final class ExchangeCheckUITests: KanvertaUITestBase {

    /// 両替チェックのタブで、市場レートと同じ数字を看板のレートに入れると判定が出る。
    func testShowsVerdictAfterEnteringBoardRate() {
        app.tabBars.buttons.element(boundBy: 1).tap()

        let marketRate = app.descendants(matching: .any)["exchange.marketRate"]
        XCTAssertTrue(marketRate.waitForExistence(timeout: 10), "市場レートが表示される")
        let mid = marketRate.value as? String ?? ""
        XCTAssertFalse(mid.isEmpty)

        let board = app.textFields["exchange.boardField"]
        board.tap()
        board.typeText(mid)

        let verdict = app.descendants(matching: .any)["exchange.verdict"]
        XCTAssertTrue(verdict.waitForExistence(timeout: 10), "判定が出る")
    }

    func testTabsSwitchBack() {
        app.tabBars.buttons.element(boundBy: 1).tap()
        XCTAssertTrue(app.textFields["exchange.boardField"].waitForExistence(timeout: 5))
        app.tabBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["numpad.1"].waitForExistence(timeout: 5))
    }
}
