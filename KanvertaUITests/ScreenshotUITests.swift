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
}
