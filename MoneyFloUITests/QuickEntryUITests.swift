import XCTest

final class QuickEntryUITests: XCTestCase {
    func testDashboardAndQuickEntryOpen() {
        let app = XCUIApplication()
        app.launchEnvironment = [
            "MONEYFLO_DEMO": "1",
            "MONEYFLO_THEME": "blush",
            "MONEYFLO_INITIAL_TAB": "dashboard"
        ]
        app.launch()

        XCTAssertTrue(app.buttons["moneyChatButton"].waitForExistence(timeout: 5))
        let quickEntry = app.buttons["quickEntryButton"]
        XCTAssertTrue(quickEntry.exists)
        quickEntry.tap()

        XCTAssertTrue(app.navigationBars["New Money Move"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Cancel"].exists)
    }
}
