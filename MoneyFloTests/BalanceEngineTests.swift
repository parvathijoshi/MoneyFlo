import XCTest
@testable import MoneyFlo

final class BalanceEngineTests: XCTestCase {
    private let now = Date()

    private var checking: Account {
        Account(id: "checking", name: "Checking", type: .checking, currency: .CAD, openingBalanceMinor: 100_000, ownerId: "a", createdAt: now, updatedAt: now)
    }

    private var savings: Account {
        Account(id: "savings", name: "Savings", type: .savings, currency: .CAD, openingBalanceMinor: 50_000, ownerId: "a", createdAt: now, updatedAt: now)
    }

    func testIncomeExpenseAndTransferBalances() {
        let transactions = [
            Transaction(id: "t1", type: .income, amountMinor: 20_000, date: now, accountId: "checking", categoryId: "salary", description: "Salary", note: nil, ownerId: "a", baseCurrency: .CAD, lockedRate: "1", baseAmountMinor: 20_000, rateSource: .automatic, rateTimestamp: now, createdAt: now, updatedAt: now),
            Transaction(id: "t2", type: .expense, amountMinor: 5_000, date: now, accountId: "checking", categoryId: "food", description: "Food", note: nil, ownerId: "a", baseCurrency: .CAD, lockedRate: "1", baseAmountMinor: 5_000, rateSource: .automatic, rateTimestamp: now, createdAt: now, updatedAt: now)
        ]
        let transfers = [
            Transfer(id: "tr1", sourceAccountId: "checking", destinationAccountId: "savings", sourceAmountMinor: 10_000, sourceCurrency: .CAD, destinationAmountMinor: 10_000, destinationCurrency: .CAD, lockedRate: "1", rateSource: .automatic, rateTimestamp: now, date: now, note: nil, ownerId: "a", createdAt: now, updatedAt: now)
        ]

        XCTAssertEqual(BalanceEngine.balanceMinor(for: checking, transactions: transactions, transfers: transfers), 105_000)
        XCTAssertEqual(BalanceEngine.balanceMinor(for: savings, transactions: transactions, transfers: transfers), 60_000)
    }

    func testBalancesAreSortedByAccountName() {
        let balances = BalanceEngine.balances(
            accounts: [savings, checking],
            transactions: [],
            transfers: []
        )
        XCTAssertEqual(balances.map(\.account.name), ["Checking", "Savings"])
    }

    func testAccountAdjustmentsChangeBalance() {
        let adjustments = [
            AccountAdjustment(
                id: "a1",
                accountId: "checking",
                amountMinor: -12_500,
                date: now,
                note: "Money lent",
                ownerId: "a",
                createdAt: now
            ),
            AccountAdjustment(
                id: "a2",
                accountId: "savings",
                amountMinor: 5_000,
                date: now,
                note: "Received",
                ownerId: "a",
                createdAt: now
            )
        ]
        XCTAssertEqual(
            BalanceEngine.balanceMinor(
                for: checking,
                transactions: [],
                transfers: [],
                adjustments: adjustments
            ),
            87_500
        )
        XCTAssertEqual(
            BalanceEngine.balanceMinor(
                for: savings,
                transactions: [],
                transfers: [],
                adjustments: adjustments
            ),
            55_000
        )
    }

    func testReconciliationAdjustmentChangesBalance() {
        var reconciled = checking
        reconciled.adjustmentMinor = -12_500
        XCTAssertEqual(
            BalanceEngine.balanceMinor(for: reconciled, transactions: [], transfers: []),
            87_500
        )
    }

    func testMissingAdjustmentCountsAsZero() {
        var legacy = checking
        legacy.adjustmentMinor = nil
        XCTAssertEqual(
            BalanceEngine.balanceMinor(for: legacy, transactions: [], transfers: []),
            100_000
        )
    }
}
