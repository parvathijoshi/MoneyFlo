import XCTest

final class ThemeUITests: XCTestCase {
    func testSwitchToNeonSyndicateAndPersistAcrossLaunch() {
        let app = XCUIApplication()
        app.launchEnvironment = [
            "MONEYFLO_DEMO": "1",
            "MONEYFLO_THEME": "blush"
        ]
        app.launch()

        XCTAssertTrue(
            app.staticTexts["Hey bestie, Parvathi"].waitForExistence(timeout: 8),
            "Blush dashboard should greet with the Blush voice"
        )
        XCTAssertTrue(app.tabBars.buttons["Home"].exists)

        app.tabBars.buttons["More"].tap()
        app.buttons["Vibe Settings"].tap()

        let neonCard = app.buttons["Neon Syndicate theme"]
        XCTAssertTrue(neonCard.waitForExistence(timeout: 4))
        neonCard.tap()

        XCTAssertTrue(
            app.tabBars.buttons["The Block"].waitForExistence(timeout: 6),
            "The app should switch to the Neon Syndicate tab labels instantly"
        )

        app.terminate()
        app.launchEnvironment = ["MONEYFLO_DEMO": "1"]
        app.launch()

        XCTAssertTrue(
            app.tabBars.buttons["The Block"].waitForExistence(timeout: 8),
            "The Neon Syndicate choice should survive a relaunch"
        )
        XCTAssertTrue(app.staticTexts["What's good, Parvathi"].waitForExistence(timeout: 4))
    }
}
