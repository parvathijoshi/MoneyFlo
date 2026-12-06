import XCTest
@testable import MoneyFlo

final class BudgetEngineTests: XCTestCase {
    private let now = Date()
    private let month = Money.monthKey(for: Date())

    private var categories: [MoneyFlo.Category] {
        [
            MoneyFlo.Category(id: "groceries", name: "Groceries", type: .expense, isDefault: true, ownerId: nil, active: true),
            MoneyFlo.Category(id: "transport", name: "Transport", type: .expense, isDefault: true, ownerId: nil, active: true)
        ]
    }

    private func transaction(owner: String, category: String, amount: Int) -> Transaction {
        Transaction(
            id: UUID().uuidString,
            type: .expense,
            amountMinor: amount,
            date: now,
            accountId: "account",
            categoryId: category,
            description: "Test",
            note: nil,
            ownerId: owner,
            baseCurrency: .CAD,
            lockedRate: "1",
            baseAmountMinor: amount,
            rateSource: .automatic,
            rateTimestamp: now,
            createdAt: now,
            updatedAt: now
        )
    }

    func testPersonalAndHouseholdAggregation() {
        let budgets = [
            MonthlyBudget(id: "a_groceries_\(month)", ownerId: "a", categoryId: "groceries", month: month, limitMinor: 30_000, createdAt: now, updatedAt: now),
            MonthlyBudget(id: "b_groceries_\(month)", ownerId: "b", categoryId: "groceries", month: month, limitMinor: 20_000, createdAt: now, updatedAt: now)
        ]
        let transactions = [
            transaction(owner: "a", category: "groceries", amount: 5_000),
            transaction(owner: "b", category: "groceries", amount: 4_000),
            transaction(owner: "a", category: "transport", amount: 3_000)
        ]

        let personal = BudgetEngine.personalProgress(
            budgets: budgets,
            transactions: transactions,
            categories: categories,
            month: month
        )
        let personalA = personal.first { $0.budget.ownerId == "a" }!
        XCTAssertEqual(personalA.spentMinor, 5_000)
        XCTAssertEqual(personalA.remainingMinor, 25_000)
        XCTAssertFalse(personalA.isOverBudget)

        let household = BudgetEngine.householdProgress(
            budgets: budgets,
            transactions: transactions,
            categories: categories,
            month: month
        )
        let groceries = household.first { $0.categoryId == "groceries" }!
        XCTAssertEqual(groceries.limitMinor, 50_000)
        XCTAssertEqual(groceries.spentMinor, 9_000)
        XCTAssertEqual(groceries.remainingMinor, 41_000)
    }

    func testOverspendDetection() {
        let budget = MonthlyBudget(id: "a_groceries_\(month)", ownerId: "a", categoryId: "groceries", month: month, limitMinor: 1_000, createdAt: now, updatedAt: now)
        let progress = BudgetEngine.personalProgress(
            budgets: [budget],
            transactions: [transaction(owner: "a", category: "groceries", amount: 1_500)],
            categories: categories,
            month: month
        ).first!
        XCTAssertTrue(progress.isOverBudget)
        XCTAssertEqual(progress.overspendMinor, 500)
    }
}
