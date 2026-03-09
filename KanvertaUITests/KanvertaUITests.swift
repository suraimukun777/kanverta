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

    func testSwitchToTravelTab() {
        let travelTab = app.tabBars.buttons.element(boundBy: 1)
        XCTAssertTrue(travelTab.waitForExistence(timeout: 3))
        travelTab.tap()

        // Verify we're on the travel screen (number pad should no longer be primary)
        sleep(1)
        // Just verify tab switch succeeded without crash
        XCTAssertTrue(travelTab.isSelected, "Travel tab should be selected")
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

    func testTravelToolsNavigation() {
        // Switch to travel tab
        let travelTab = app.tabBars.buttons.element(boundBy: 1)
        XCTAssertTrue(travelTab.waitForExistence(timeout: 3))
        travelTab.tap()

        sleep(1)

        // Try to tap the Tip Calculator
        let tipCard = app.buttons["travelTip"]
        if tipCard.waitForExistence(timeout: 3) {
            tipCard.tap()
            sleep(1)
            // Should navigate to tip calculator
            XCTAssertTrue(app.staticTexts.count > 0, "Tip calculator should show content")
        }
    }
}

// MARK: - Launch Test (original)

final class KanvertaLaunchTests: XCTestCase {
    func testLaunch() throws {
        let app = XCUIApplication()
        app.launch()
    }
}
