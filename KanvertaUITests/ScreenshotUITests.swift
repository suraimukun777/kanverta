import XCTest

/// App Store 用のスクリーンショットを撮る。通常のテストでは走らせない。
///
/// 撮るとき:
/// `TEST_RUNNER_KANVERTA_SCREENSHOTS=1 TEST_RUNNER_KANVERTA_LANG=ja xcodebuild test ... -only-testing:KanvertaUITests/ScreenshotUITests`
/// （xcodebuild は TEST_RUNNER_ を外してテストランナーへ渡す）。
/// 画像は xcresult の添付ファイルになる（名前は shot-<番号>-<画面>）。
final class ScreenshotUITests: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        let env = ProcessInfo.processInfo.environment
        guard env["KANVERTA_SCREENSHOTS"] == "1" else {
            throw XCTSkip("スクリーンショット撮影用。KANVERTA_SCREENSHOTS=1 のときだけ走る")
        }
        continueAfterFailure = false
        let lang = env["KANVERTA_LANG"] ?? "ja"
        let locale = lang == "ja" ? "ja_JP" : "en_US"
        app = XCUIApplication()
        app.launchArguments += [
            "-hasCompletedOnboarding", "YES",
            "-AppleLanguages", "(\(lang))",
            "-AppleLocale", locale,
        ]
        // 位置情報・トラッキングの確認が出たら閉じる
        addUIInterruptionMonitor(withDescription: "system alerts") { alert in
            for label in ["Ask App Not to Track", "Appにトラッキングしないように要求",
                          "Don’t Allow", "許可しない"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        if env["KANVERTA_SHOW_ADS"] == "1" { app.launchArguments.append("-debugShowAds") }
        app.launch()
        XCTAssertTrue(app.buttons["numpad.1"].waitForExistence(timeout: 10))
        dismissSpringboardAlerts()
    }

    private func dismissSpringboardAlerts() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<6 {
            Thread.sleep(forTimeInterval: 1.0)
            let alert = springboard.alerts.firstMatch
            guard alert.exists else { continue }
            for label in ["Ask App Not to Track", "Appにトラッキングしないように要求",
                          "Don’t Allow", "許可しない"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                break
            }
        }
        // GPS の提案バナーが出ていたら閉じる
        let dismiss = app.buttons["gps.suggestion.dismiss"]
        if dismiss.exists { dismiss.tap() }
    }

    private func tap(_ keys: String...) {
        for key in keys { app.buttons["numpad.\(key)"].tap() }
    }

    private func clearInput() {
        app.buttons["numpad.delete"].press(forDuration: 0.8)
    }

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 1.5)  // アニメーションとレート取得を待つ
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testCaptureStoreScreenshots() {
        // 換算: 100 USD → JPY
        clearInput()
        tap("1", "0", "0")
        shot("shot-convert")

        // 計算: 式を打ち終えたところ（= を押す前）
        clearInput()
        tap("1", "2", "0", "add", "3", "5", "add", "4", "8")
        shot("shot-formula-pending")
        tap("equals")
        shot("shot-formula-committed")

        // チャート
        clearInput()
        tap("1", "0", "0")
        app.buttons["chartButton"].tap()
        let oneYear = app.buttons["1Y"]
        if oneYear.waitForExistence(timeout: 5) { oneYear.tap() }
        Thread.sleep(forTimeInterval: 3.0)
        shot("shot-chart")
    }

    /// ウィジェットの追加画面（ギャラリー）に出る Kanverta のウィジェットを、
    /// 1つずつ切り抜いて撮る。ギャラリーは実データで描くので、ホーム画面に
    /// 置かなくても本物の見た目が撮れる。先にアプリを起動してウィジェット用の
    /// データ（最後に換算したペアのレート）を書かせておく。
    func testCaptureWidgets() {
        // 1回換算して、クイック換算ウィジェットにも本物のレートを書かせる
        clearInput()
        tap("1", "0", "0")
        Thread.sleep(forTimeInterval: 6.0)  // レート取得とウィジェットへの書き込みを待つ
        dismissSpringboardAlerts()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 1.5)
        closeAlertIfAny(springboard)
        openKanvertaInWidgetGallery(springboard)
        for page in 0..<4 {
            Thread.sleep(forTimeInterval: 1.5)
            // 今のページの中央にあるもの（前後のページのものは画面の端にはみ出している）
            let candidates = springboard.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Kanverta,'"))
                .allElementsBoundByIndex
            let screenMidX = springboard.frame.midX
            if let widget = candidates.min(by: { abs($0.frame.midX - screenMidX) < abs($1.frame.midX - screenMidX) }) {
                let attachment = XCTAttachment(screenshot: widget.screenshot())
                attachment.name = "shot-widget-\(page)"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
            springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
                .press(forDuration: 0.05, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)))
        }
    }

    /// 編集モード → ウィジェットを追加 → 「Kanverta」で検索して開く。
    private func openKanvertaInWidgetGallery(_ springboard: XCUIApplication) {
        let editButton = springboard.buttons.matching(NSPredicate(format: "label IN %@", ["編集", "Edit"])).firstMatch
        if !editButton.exists {
            springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).press(forDuration: 1.5)
            // アイコンの上を押した場合はメニューが出るので「ホーム画面を編集」を選ぶ
            let editHome = springboard.buttons.matching(
                NSPredicate(format: "label IN %@", ["ホーム画面を編集", "Edit Home Screen"])
            ).firstMatch
            if editHome.waitForExistence(timeout: 2) { editHome.tap() }
        }
        XCTAssertTrue(editButton.waitForExistence(timeout: 5))
        let addMenu = springboard.buttons.matching(NSPredicate(format: "label IN %@", ["ウィジェットを追加", "Add Widget"])).firstMatch
        for _ in 0..<3 where !addMenu.exists {
            Thread.sleep(forTimeInterval: 1.0)
            editButton.tap()
            _ = addMenu.waitForExistence(timeout: 3)
        }
        XCTAssertTrue(addMenu.exists)
        addMenu.tap()
        let search = springboard.searchFields.matching(
            NSPredicate(format: "placeholderValue IN %@", ["ウィジェットを検索", "Search Widgets"])
        ).firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1.5)
        search.tap()
        Thread.sleep(forTimeInterval: 0.5)
        springboard.typeText("Kanverta")
        let result = springboard.cells.matching(NSPredicate(format: "label == 'Kanverta'")).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        result.tap()
    }

    /// 位置情報・トラッキングの確認は、ホーム画面に出てからも遅れて現れる。
    private func closeAlertIfAny(_ springboard: XCUIApplication) {
        let alert = springboard.alerts.firstMatch
        guard alert.waitForExistence(timeout: 2) else { return }
        for label in ["許可しない", "Don’t Allow", "Appにトラッキングしないように要求", "Ask App Not to Track"]
            where alert.buttons[label].exists {
            alert.buttons[label].tap()
            Thread.sleep(forTimeInterval: 1.0)
            return
        }
    }

    private func shotNamed(_ name: String, _ target: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
