import XCTest
@testable import MoneyFlo

@MainActor
final class ThemePreferenceTests: XCTestCase {
    private let memberID = "member-theme-test"

    private func makeEnvironment() -> AppEnvironment {
        let household = Household(
            id: "household-theme-test",
            memberUids: [memberID],
            baseCurrency: .CAD,
            createdBy: memberID,
            createdAt: Date(),
            invite: nil,
            activityStartedAt: nil
        )
        let member = MemberProfile.new(
            id: memberID,
            displayName: "Tester",
            displayCurrency: .CAD
        )
        return AppEnvironment(
            household: household,
            members: [member],
            accounts: [],
            categories: [],
            transactions: [],
            transfers: [],
            budgets: [],
            goals: [],
            contributions: [],
            loans: [],
            loanPayments: [],
            currentMemberID: memberID,
            isFirebaseConfigured: false
        )
    }

    private func resetPreference() {
        AppThemeStore.clearLocalOverride(uid: memberID)
    }

    func testMissingPreferenceFallsBackToBlush() {
        resetPreference()
        let environment = makeEnvironment()
        environment.members[0].themeID = nil
        environment.applyThemePreference()
        XCTAssertEqual(environment.themeID, .blush)
    }

    func testDeviceOverrideWinsAndPersists() {
        resetPreference()
        let environment = makeEnvironment()
        environment.applyThemePreference()
        environment.setTheme(.neonSyndicate)

        XCTAssertEqual(environment.themeID, .neonSyndicate)
        XCTAssertEqual(AppThemeStore.loadLocalOverride(uid: memberID), .neonSyndicate)

        let relaunched = makeEnvironment()
        relaunched.applyThemePreference()
        XCTAssertEqual(relaunched.themeID, .neonSyndicate)
    }

    func testProfileThemeIsFallbackForNewDevice() {
        let environment = makeEnvironment()
        AppThemeStore.clearLocalOverride(uid: memberID)
        environment.members[0].themeID = ThemeID.neonSyndicate.rawValue

        environment.applyThemePreference()

        XCTAssertEqual(environment.themeID, .neonSyndicate)
        XCTAssertEqual(AppThemeStore.loadLocalOverride(uid: memberID), .neonSyndicate)
    }

    func testUnknownProfileThemeFallsBackToBlush() {
        let environment = makeEnvironment()
        AppThemeStore.clearLocalOverride(uid: memberID)
        environment.members[0].themeID = "not-a-theme"

        environment.applyThemePreference()

        XCTAssertEqual(environment.themeID, .blush)
    }

    func testThemeSelectionDoesNotAlterFinancialData() {
        let environment = makeEnvironment()
        let before = environment.household.baseCurrency
        environment.setTheme(.neonSyndicate)
        environment.setTheme(.blush)
        XCTAssertEqual(environment.household.baseCurrency, before)
        XCTAssertTrue(environment.transactions.isEmpty)
        XCTAssertTrue(environment.accountAdjustments.isEmpty)
    }
}
