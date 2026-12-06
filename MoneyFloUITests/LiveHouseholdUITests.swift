import XCTest

final class LiveHouseholdUITests: XCTestCase {
    func testCreateAccountAndHousehold() {
        let app = XCUIApplication()
        app.launch()

        // If a previous run left a session on this simulator, the dashboard is already reachable.
        if app.buttons["Add transaction"].waitForExistence(timeout: 3) {
            return
        }

        let createAccountEntry = app.buttons["Create a new account"]
        XCTAssertTrue(createAccountEntry.waitForExistence(timeout: 15))
        createAccountEntry.tap()

        let emailField = app.textFields["Email"]
        XCTAssertTrue(emailField.waitForExistence(timeout: 5))
        let uniqueEmail = "moneyflo.uitest.\(Int(Date().timeIntervalSince1970))@gmail.com"
        emailField.tap()
        emailField.typeText(uniqueEmail)

        let passwordField = app.secureTextFields["Password"]
        passwordField.tap()
        passwordField.typeText("MoneyFlo2026!")

        let createAccountButton = app.buttons["Create account"]
        XCTAssertTrue(createAccountButton.exists)
        createAccountButton.tap()

        let displayNameField = app.textFields["Display name"]
        XCTAssertTrue(displayNameField.waitForExistence(timeout: 20))
        displayNameField.tap()
        displayNameField.typeText("Test User")

        let createHouseholdButton = app.buttons["Create household"]
        XCTAssertTrue(createHouseholdButton.waitForExistence(timeout: 5))
        createHouseholdButton.tap()

        XCTAssertTrue(
            app.buttons["Add transaction"].waitForExistence(timeout: 30),
            "Expected the live dashboard after creating a household"
        )
    }
}

extension LiveHouseholdUITests {
    func testAddAccountAndTransactionLive() {
        let app = XCUIApplication()
        app.launch()
        ensureSignedIn(app)

        let suffix = Int(Date().timeIntervalSince1970) % 100_000
        let accountName = "Test Checking \(suffix)"
        let description = "Coffee \(suffix)"

        app.tabBars.buttons["More"].tap()
        XCTAssertTrue(app.buttons["Accounts"].waitForExistence(timeout: 5))
        app.buttons["Accounts"].tap()
        XCTAssertTrue(app.buttons["Add account"].waitForExistence(timeout: 5))
        app.buttons["Add account"].tap()

        let nameField = app.textFields["Account name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText(accountName)
        let openingField = app.textFields["Opening balance"]
        openingField.tap()
        openingField.typeText("1000")
        app.buttons["Save"].tap()

        XCTAssertTrue(app.staticTexts[accountName].waitForExistence(timeout: 20))

        app.tabBars.buttons["Dashboard"].tap()
        app.buttons["Add transaction"].tap()

        let amountField = app.textFields["Amount"]
        XCTAssertTrue(amountField.waitForExistence(timeout: 5))
        amountField.tap()
        amountField.typeText("25.50")
        let descriptionField = app.textFields["Description"]
        descriptionField.tap()
        descriptionField.typeText(description)
        app.buttons["Save"].tap()

        XCTAssertTrue(
            app.staticTexts[description].waitForExistence(timeout: 20),
            "Expected the live transaction to appear after the Firestore round-trip"
        )
    }

    func testCreatePartnerInviteLive() {
        let app = XCUIApplication()
        app.launch()
        ensureSignedIn(app)

        app.tabBars.buttons["More"].tap()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 5))
        app.buttons["Settings"].tap()

        let email = "moneyflo.partner.\(Int(Date().timeIntervalSince1970))@gmail.com"
        let inviteEmailField = app.textFields["Partner's email"]
        XCTAssertTrue(inviteEmailField.waitForExistence(timeout: 10))
        inviteEmailField.tap()
        inviteEmailField.typeText(email)
        app.buttons["Create invite code"].tap()

        let codeLabel = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Invite code:'")).firstMatch
        XCTAssertTrue(codeLabel.waitForExistence(timeout: 15))
    }

    private func ensureSignedIn(_ app: XCUIApplication) {
        if app.buttons["Add transaction"].waitForExistence(timeout: 8) {
            return
        }
        let createAccountEntry = app.buttons["Create a new account"]
        XCTAssertTrue(createAccountEntry.waitForExistence(timeout: 15))
        createAccountEntry.tap()
        let emailField = app.textFields["Email"]
        emailField.tap()
        emailField.typeText("moneyflo.uitest.\(Int(Date().timeIntervalSince1970))@gmail.com")
        let passwordField = app.secureTextFields["Password"]
        passwordField.tap()
        passwordField.typeText("MoneyFlo2026!")
        app.buttons["Create account"].tap()
        let displayNameField = app.textFields["Display name"]
        XCTAssertTrue(displayNameField.waitForExistence(timeout: 20))
        displayNameField.tap()
        displayNameField.typeText("Test User")
        app.buttons["Create household"].tap()
        XCTAssertTrue(app.buttons["Add transaction"].waitForExistence(timeout: 30))
    }
}

extension LiveHouseholdUITests {
    func testPartnerJoinsHousehold() {
        let app = XCUIApplication()
        app.launch()
        resetToSignedOut(app)
        ensureSignedIn(app)

        let suffix = Int(Date().timeIntervalSince1970) % 100_000
        let accountName = "Shared Checking \(suffix)"
        let sharedDescription = "Shared item \(suffix)"

        // Member A creates an account and a transaction before inviting member B.
        app.tabBars.buttons["More"].tap()
        XCTAssertTrue(app.buttons["Accounts"].waitForExistence(timeout: 5))
        app.buttons["Accounts"].tap()
        app.buttons["Add account"].tap()
        let accountNameField = app.textFields["Account name"]
        XCTAssertTrue(accountNameField.waitForExistence(timeout: 5))
        accountNameField.tap()
        accountNameField.typeText(accountName)
        let openingField = app.textFields["Opening balance"]
        openingField.tap()
        openingField.typeText("500")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts[accountName].waitForExistence(timeout: 20))

        app.tabBars.buttons["Dashboard"].tap()
        app.buttons["Add transaction"].tap()
        let amountField = app.textFields["Amount"]
        XCTAssertTrue(amountField.waitForExistence(timeout: 5))
        amountField.tap()
        amountField.typeText("12.34")
        let descriptionField = app.textFields["Description"]
        descriptionField.tap()
        descriptionField.typeText(sharedDescription)
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts[sharedDescription].waitForExistence(timeout: 20))


        openSettings(app)

        let householdIDLabel = app.staticTexts["householdIDValue"]
        XCTAssertTrue(householdIDLabel.waitForExistence(timeout: 10))
        let householdID = householdIDLabel.label
        XCTAssertNotEqual(householdID, "—")

        let partnerEmail = "moneyflo.partner.\(Int(Date().timeIntervalSince1970))@gmail.com"
        let inviteEmailField = app.textFields["Partner's email"]
        inviteEmailField.tap()
        inviteEmailField.typeText(partnerEmail)
        app.buttons["Create invite code"].tap()

        let codeLabel = app.staticTexts["inviteCodeValue"]
        XCTAssertTrue(codeLabel.waitForExistence(timeout: 15))
        let inviteCode = codeLabel.label.replacingOccurrences(of: "Invite code: ", with: "")

        let signOutButton = app.buttons["Sign out"]
        if !signOutButton.isHittable {
            app.swipeUp()
            app.swipeUp()
        }
        XCTAssertTrue(signOutButton.waitForExistence(timeout: 5))
        signOutButton.tap()

        let createAccountEntry = app.buttons["Create a new account"]
        XCTAssertTrue(createAccountEntry.waitForExistence(timeout: 15))
        createAccountEntry.tap()

        let emailField = app.textFields["Email"]
        emailField.tap()
        emailField.typeText(partnerEmail)
        let passwordField = app.secureTextFields["Password"]
        passwordField.tap()
        passwordField.typeText("MoneyFlo2026!")
        app.buttons["Create account"].tap()

        let displayNameField = app.textFields["Display name"]
        XCTAssertTrue(displayNameField.waitForExistence(timeout: 20))
        displayNameField.tap()
        displayNameField.typeText("Test Partner")

        app.buttons["Join"].tap()

        let joinIDField = app.textFields["Household ID"]
        XCTAssertTrue(joinIDField.waitForExistence(timeout: 5))
        joinIDField.tap()
        joinIDField.typeText(householdID)

        let joinCodeField = app.textFields["Invite code"]
        joinCodeField.tap()
        joinCodeField.typeText(inviteCode)

        app.buttons["Join household"].tap()

        if !app.buttons["Add transaction"].waitForExistence(timeout: 25) {
            let labels = app.staticTexts.allElementsBoundByIndex.map { $0.label }
            print("JOIN_FAILURE_TEXTS:", labels)
            XCTFail("Join did not reach the dashboard")
            return
        }
        XCTAssertTrue(app.staticTexts["Hello, Test Partner"].waitForExistence(timeout: 10))

        app.tabBars.buttons["Transactions"].tap()
        app.buttons["Household"].tap()
        XCTAssertTrue(
            app.staticTexts[sharedDescription].waitForExistence(timeout: 20),
            "Expected the partner to see the first member's shared transaction"
        )
    }

    private func openSettings(_ app: XCUIApplication) {
        app.tabBars.buttons["More"].tap()
        for _ in 0..<3 {
            if app.buttons["Settings"].waitForExistence(timeout: 1) {
                break
            }
            let backButton = app.navigationBars.buttons.firstMatch
            if backButton.exists {
                backButton.tap()
            } else {
                break
            }
        }
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 10))
        app.buttons["Settings"].tap()
    }

    private func resetToSignedOut(_ app: XCUIApplication) {
        if app.buttons["Add transaction"].waitForExistence(timeout: 5) {
            openSettings(app)
            let signOutButton = app.buttons["Sign out"]
            if !signOutButton.isHittable { app.swipeUp(); app.swipeUp() }
            if signOutButton.waitForExistence(timeout: 5) {
                signOutButton.tap()
            }
        } else if app.buttons["Sign out"].waitForExistence(timeout: 3) {
            app.buttons["Sign out"].tap()
        }
    }
}
