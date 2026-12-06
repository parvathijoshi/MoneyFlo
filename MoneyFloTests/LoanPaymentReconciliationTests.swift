import XCTest
@testable import MoneyFlo

@MainActor
final class LoanPaymentReconciliationTests: XCTestCase {
    private let memberID = "member-loan-test"

    private struct FixedRateService: ExchangeRateProviding {
        let rate: Decimal

        func quote(
            from: CurrencyCode,
            to: CurrencyCode,
            manualOverrides: [String: ManualRateOverride]
        ) async throws -> ExchangeRateQuote {
            ExchangeRateQuote(
                from: from,
                to: to,
                rate: rate,
                source: .automatic,
                effectiveDate: Date(),
                fetchedAt: Date()
            )
        }
    }

    private func makeEnvironment(
        accountCurrency: CurrencyCode = .CAD,
        openingBalanceMinor: Int = 100_000,
        loanBalanceMinor: Int = 100_000
    ) -> AppEnvironment {
        let account = Account(
            id: "account",
            name: "Test Account",
            type: .checking,
            currency: accountCurrency,
            openingBalanceMinor: openingBalanceMinor,
            ownerId: memberID,
            createdAt: Date(),
            updatedAt: Date()
        )
        let loan = Loan(
            id: "loan",
            name: "Test Loan",
            balanceMinor: loanBalanceMinor,
            annualRate: nil,
            ownerId: memberID,
            status: .active,
            createdAt: Date(),
            updatedAt: Date()
        )
        return AppEnvironment(
            household: Household(
                id: "household",
                memberUids: [memberID],
                baseCurrency: .CAD,
                createdBy: memberID,
                createdAt: Date(),
                invite: nil,
                activityStartedAt: nil
            ),
            members: [MemberProfile.new(id: memberID, displayName: "Tester", displayCurrency: .CAD)],
            accounts: [account],
            categories: [],
            transactions: [],
            transfers: [],
            budgets: [],
            goals: [],
            contributions: [],
            loans: [loan],
            loanPayments: [],
            currentMemberID: memberID,
            isFirebaseConfigured: false,
            rateService: FixedRateService(rate: 60)
        )
    }

    func testSameCurrencyPaymentDebitsAccount() async throws {
        let environment = makeEnvironment()
        try await environment.logPayment(
            loanId: "loan",
            amountMinor: 10_000,
            date: Date(),
            accountId: "account"
        )

        XCTAssertEqual(environment.loans[0].balanceMinor, 90_000)
        XCTAssertEqual(environment.loanPayments.count, 1)
        XCTAssertEqual(environment.loanPayments[0].accountAmountMinor, 10_000)
        XCTAssertEqual(environment.loanPayments[0].accountCurrency, .CAD)
        XCTAssertEqual(environment.accountAdjustments.count, 1)
        XCTAssertEqual(environment.accountAdjustments[0].amountMinor, -10_000)
        XCTAssertEqual(environment.accountBalances.first?.balanceMinor, 90_000)
    }

    func testCrossCurrencyPaymentLocksRateAndDebitsConvertedAmount() async throws {
        let environment = makeEnvironment(
            accountCurrency: .INR,
            openingBalanceMinor: 1_000_000
        )
        try await environment.logPayment(
            loanId: "loan",
            amountMinor: 10_000,
            date: Date(),
            accountId: "account"
        )

        XCTAssertEqual(environment.loanPayments[0].accountAmountMinor, 600_000)
        XCTAssertEqual(environment.loanPayments[0].accountCurrency, .INR)
        XCTAssertEqual(environment.loanPayments[0].lockedRate, "60")
        XCTAssertEqual(environment.accountAdjustments[0].amountMinor, -600_000)
        XCTAssertEqual(environment.accountBalances.first?.balanceMinor, 400_000)
    }

    func testDeletingPaymentRestoresLoanAndAccount() async throws {
        let environment = makeEnvironment()
        try await environment.logPayment(
            loanId: "loan",
            amountMinor: 10_000,
            date: Date(),
            accountId: "account"
        )
        let paymentID = environment.loanPayments[0].id

        try await environment.deleteLoanPayment(id: paymentID)

        XCTAssertEqual(environment.loans[0].balanceMinor, 100_000)
        XCTAssertTrue(environment.loanPayments.isEmpty)
        XCTAssertTrue(environment.accountAdjustments.isEmpty)
        XCTAssertEqual(environment.accountBalances.first?.balanceMinor, 100_000)
    }

    func testEditingAmountReplacesAdjustmentAndReconciles() async throws {
        let environment = makeEnvironment()
        try await environment.logPayment(
            loanId: "loan",
            amountMinor: 10_000,
            date: Date(),
            accountId: "account"
        )
        let payment = environment.loanPayments[0]

        try await environment.updateLoanPayment(
            paymentId: payment.id,
            amountMinor: 20_000,
            date: payment.date,
            accountId: "account"
        )

        XCTAssertEqual(environment.loans[0].balanceMinor, 80_000)
        XCTAssertEqual(environment.loanPayments[0].amountMinor, 20_000)
        XCTAssertEqual(environment.loanPayments[0].accountAmountMinor, 20_000)
        XCTAssertEqual(environment.accountAdjustments.count, 1)
        XCTAssertEqual(environment.accountAdjustments[0].amountMinor, -20_000)
        XCTAssertEqual(environment.accountBalances.first?.balanceMinor, 80_000)
    }

    func testPaymentCannotExceedLoanBalance() async throws {
        let environment = makeEnvironment()
        do {
            try await environment.logPayment(
                loanId: "loan",
                amountMinor: 100_001,
                date: Date(),
                accountId: "account"
            )
            XCTFail("Expected payment to be rejected")
        } catch {
            XCTAssertEqual(error as? LedgerError, .paymentExceedsBalance)
        }
        XCTAssertTrue(environment.loanPayments.isEmpty)
        XCTAssertTrue(environment.accountAdjustments.isEmpty)
    }
}
