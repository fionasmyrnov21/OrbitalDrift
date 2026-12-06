import XCTest

final class FlightDeckUITests: XCTestCase {
    let app = XCUIApplication()
    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launchArguments = name.contains("RenderedFrameSample") ? ["-measure-frames"] : []
        app.launchArguments += ["-simulate-entry-timeout"]
        app.launch()
    }

    private func tap(_ key: String, timeout: Double = 6, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[key]
        XCTAssertTrue(button.waitForExistence(timeout: timeout), key, file: file, line: line)
        button.tap()
    }
    private func capture(_ name: String) {
        let image = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(data: image.pngRepresentation, uniformTypeIdentifier: "public.png")
        attachment.name = name + ".png"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    private func launchInWindow() {
        let button = app.buttons["release"]
        let deadline = Date().addingTimeInterval(18)
        var sawOutsideWindow = false
        while Date() < deadline {
            let value = button.value as? String
            if value == "orbit" { sawOutsideWindow = true }
            if sawOutsideWindow && value == "aligned" {
                button.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.45)).tap()
                return
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.06))
        }
        XCTFail("No launch window appeared")
    }

    func testPrivacyPolicyAndOfflineFlight() {
        for language in ["en", "ru"] {
            app.terminate()
            app.launchArguments = ["-simulate-entry-timeout", "-language", language]
            app.launch()
            let policy = app.buttons["privacyPolicy"]
            XCTAssertTrue(policy.waitForExistence(timeout: 8))
            XCTAssertTrue(policy.isHittable)
            XCTAssertEqual(policy.label, language == "ru" ? "Политика конфиденциальности" : "Privacy Policy")
            policy.tap()
            XCTAssertTrue(app.webViews["https://gtappinfo.top/a-vdm-30/privacy-policy/"].waitForExistence(timeout: 8))
            tap("closePolicy")
            XCTAssertTrue(policy.waitForExistence(timeout: 4))
        }
        tap("launchFlight")
        tap("mode-endless")
        XCTAssertTrue(app.buttons["release"].waitForExistence(timeout: 6))
    }

    func testFullscreenBrowserRotationAndPortraitGame() {
        let device = XCUIDevice.shared
        defer { device.orientation = .portrait }
        device.orientation = .portrait
        tap("privacyPolicy")
        let browser = app.webViews["https://gtappinfo.top/a-vdm-30/privacy-policy/"]
        XCTAssertTrue(browser.waitForExistence(timeout: 8))
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft, .landscapeRight] {
            device.orientation = orientation
            assertBrowserFillsWindow(browser, landscape: orientation.isLandscape)
            XCTAssertTrue(app.buttons["closePolicy"].isHittable)
        }
        tap("closePolicy")
        tap("launchFlight")
        tap("mode-endless")
        device.orientation = .landscapeLeft
        XCTAssertTrue(app.buttons["release"].waitForExistence(timeout: 6))
        let game = app.windows.firstMatch.frame
        XCTAssertLessThan(game.width, game.height)
    }

    func testSavedBrowserFillsLandscapeScreen() {
        let device = XCUIDevice.shared
        defer { device.orientation = .portrait }
        let address = "https://gtappinfo.top/a-vdm-30/privacy-policy/"
        let entry = Data(#"{"address":"\#(address)","token":"test"}"#.utf8)
        let encoded = entry.map { String(format: "%02x", $0) }.joined()
        app.terminate()
        app.launchArguments = ["-savedEntry", "<" + encoded + ">"]
        app.launch()
        let browser = app.webViews[address]
        XCTAssertTrue(browser.waitForExistence(timeout: 8))
        device.orientation = .landscapeRight
        assertBrowserFillsWindow(browser, landscape: true)
        XCTAssertFalse(app.buttons["closePolicy"].exists)
    }

    private func assertBrowserFillsWindow(_ browser: XCUIElement, landscape: Bool) {
        let window = app.windows.firstMatch
        let layout = NSPredicate { _, _ in
            let screen = window.frame
            return !screen.isEmpty && (screen.width > screen.height) == landscape && browser.frame.equalTo(screen)
        }
        let settled = XCTNSPredicateExpectation(predicate: layout, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 8), .completed,
                       "Web view: \(browser.frame), window: \(window.frame)")
    }

    func testPortraitScreensAndRealFlight() {
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.buttons["launchFlight"].waitForExistence(timeout: 6))
        capture("01-flight-deck")
        tap("hangar")
        XCTAssertTrue(app.buttons["ship-0"].exists)
        capture("02-hangar")
        tap("ship-1")
        XCTAssertTrue(app.staticTexts["Wraith"].exists)
        tap("back")
        tap("launchFlight")
        capture("03-flight-modes")
        tap("mode-challenge")
        capture("04-challenges")
        tap("mission-0")
        XCTAssertTrue(app.buttons["release"].waitForExistence(timeout: 6))
        capture("05-orbital-flight")
        let result = app.buttons["returnHome"]
        for attempt in 0..<3 {
            launchInWindow()
            XCTAssertTrue(result.waitForExistence(timeout: 12))
            if app.staticTexts["Mission complete"].exists { break }
            if attempt < 2 { tap("again") }
        }
        XCTAssertTrue(app.staticTexts["Mission complete"].exists)
        capture("06-flight-report")
        tap("returnHome")
        tap("log")
        capture("07-flight-log")
        app.buttons["Recent flights"].tap()
        XCTAssertTrue(app.staticTexts["Challenges"].exists)
        tap("back")
        tap("launchFlight")
        tap("mode-training")
        XCTAssertTrue(app.buttons["release"].waitForExistence(timeout: 6))
        for _ in 0..<3 {
            launchInWindow()
            if app.staticTexts["GRAVITY ASSIST"].waitForExistence(timeout: 6) { break }
        }
        XCTAssertTrue(app.staticTexts["GRAVITY ASSIST"].exists)
        capture("08-flight-school")
        tap("pause")
        XCTAssertTrue(app.staticTexts["Flight paused"].exists)
        tap("resume")
        tap("pause")
        tap("endFlight")
        tap("returnHome")
    }
    func testDailyBackgroundSettingsAndLanguage() {
        tap("daily")
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 6))
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.buttons["resume"].waitForExistence(timeout: 5))
        tap("resume")
        tap("pause")
        tap("endFlight")
        tap("returnHome")
        tap("settings")
        tap("language-ru")
        XCTAssertTrue(app.staticTexts["Настройки"].exists)
        tap("language-en")
        XCTAssertTrue(app.staticTexts["Settings"].exists)
        tap("back")
    }
    func testRenderedFrameSampleOnStableOrbit() {
        tap("launchFlight")
        tap("mode-endless")
        XCTAssertTrue(app.buttons["release"].waitForExistence(timeout: 6))
        let deadline = expectation(description: "Collect frames on a stable orbit")
        DispatchQueue.main.asyncAfter(deadline: .now() + 9) { deadline.fulfill() }
        wait(for: [deadline], timeout: 14)
        tap("pause")
        XCTAssertTrue(app.staticTexts["Flight paused"].exists)
    }
}
