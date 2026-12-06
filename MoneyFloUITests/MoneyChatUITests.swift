import XCTest

final class MoneyChatUITests: XCTestCase {
    func testSendMessageParseAndConfirm() {
        let app = XCUIApplication()
        app.launchEnvironment = [
            "MONEYFLO_DEMO": "1",
            "MONEYFLO_THEME": "neonSyndicate",
            "MONEYFLO_INITIAL_TAB": "dashboard"
        ]
        app.launch()

        let chatButton = app.buttons["moneyChatButton"]
        XCTAssertTrue(chatButton.waitForExistence(timeout: 8))
        chatButton.tap()

        XCTAssertTrue(app.navigationBars["The Wire"].waitForExistence(timeout: 4))

        let composer = app.descendants(matching: .any)
            .matching(identifier: "chatComposer")
            .firstMatch
        XCTAssertTrue(composer.waitForExistence(timeout: 4))
        composer.tap()
        composer.typeText("spent 20 on groceries")
        app.buttons["chatSendButton"].tap()

        XCTAssertTrue(
            app.staticTexts["Log it?"].waitForExistence(timeout: 5),
            "The parser should offer a confirm card"
        )
        app.buttons["chatConfirmButton"].tap()

        let logged = app.descendants(matching: .any)
            .matching(identifier: "chatLoggedLabel")
            .firstMatch
        XCTAssertTrue(logged.waitForExistence(timeout: 5))
    }
}
