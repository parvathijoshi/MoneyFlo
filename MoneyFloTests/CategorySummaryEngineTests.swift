import XCTest
@testable import MoneyFlo

final class CategorySummaryEngineTests: XCTestCase {
    private let now = Date()
    private let month = "2026-12"

    private var categories: [MoneyFlo.Category] {
        [
            MoneyFlo.Category(id: "groceries", name: "Groceries", emoji: "🛒", type: .expense, isDefault: true, ownerId: nil, active: true),
            MoneyFlo.Category(id: "rent", name: "Rent", emoji: "🏠", type: .expense, isDefault: true, ownerId: nil, active: true)
        ]
    }

    private func transaction(
        _ amountMinor: Int,
        categoryId: String = "groceries",
        type: EntryType = .expense,
        ownerId: String,
        date: Date? = nil
    ) -> Transaction {
        Transaction(
            id: UUID().uuidString,
            type: type,
            amountMinor: amountMinor,
            date: date ?? now,
            accountId: "checking",
            categoryId: categoryId,
            description: "Test",
            note: nil,
            ownerId: ownerId,
            baseCurrency: .CAD,
            lockedRate: "1",
            baseAmountMinor: amountMinor,
            rateSource: .automatic,
            rateTimestamp: now,
            createdAt: now,
            updatedAt: now
        )
    }

    private func budget(
        _ limitMinor: Int,
        categoryId: String = "groceries",
        ownerId: String,
        month: String? = nil
    ) -> MonthlyBudget {
        MonthlyBudget(
            id: UUID().uuidString,
            ownerId: ownerId,
            categoryId: categoryId,
            month: month ?? self.month,
            limitMinor: limitMinor,
            createdAt: now,
            updatedAt: now
        )
    }

    func testHouseholdCombinesSpendingAndLimits() {
        let transactions = [
            transaction(20_000, ownerId: "a"),
            transaction(15_000, ownerId: "b")
        ]
        let budgets = [
            budget(30_000, ownerId: "a"),
            budget(20_000, ownerId: "b")
        ]
        let rows = CategorySummaryEngine.rows(
            transactions: transactions,
            budgets: budgets,
            categories: categories,
            ownerIDs: ["a", "b"],
            month: month
        )
        let groceries = rows.first { $0.id == "groceries" }
        XCTAssertEqual(groceries?.spentMinor, 35_000)
        XCTAssertEqual(groceries?.limitMinor, 50_000)
        XCTAssertEqual(groceries?.isOverLimit, false)
    }

    func testPersonalScopeUsesOnlyThatOwnersBudgetAndSpending() {
        let transactions = [
            transaction(20_000, ownerId: "a"),
            transaction(15_000, ownerId: "b")
        ]
        let budgets = [
            budget(30_000, ownerId: "a"),
            budget(20_000, ownerId: "b")
        ]
        let rows = CategorySummaryEngine.rows(
            transactions: transactions,
            budgets: budgets,
            categories: categories,
            ownerIDs: ["a"],
            month: month
        )
        XCTAssertEqual(rows.first?.spentMinor, 20_000)
        XCTAssertEqual(rows.first?.limitMinor, 30_000)
    }

    func testOverLimitCategorySortsFirstAndFlagsOver() {
        let transactions = [
            transaction(50_000, categoryId: "groceries", ownerId: "a"),
            transaction(5_000, categoryId: "rent", ownerId: "a")
        ]
        let budgets = [
            budget(30_000, categoryId: "groceries", ownerId: "a"),
            budget(100_000, categoryId: "rent", ownerId: "a")
        ]
        let rows = CategorySummaryEngine.rows(
            transactions: transactions,
            budgets: budgets,
            categories: categories,
            ownerIDs: ["a"],
            month: month
        )
        XCTAssertEqual(rows.first?.id, "groceries")
        XCTAssertTrue(rows.first?.isOverLimit ?? false)
        XCTAssertEqual(rows.first?.progress ?? 0, 50_000.0 / 30_000.0, accuracy: 0.0001)
    }

    func testBudgetWithoutSpendingAppears() {
        let rows = CategorySummaryEngine.rows(
            transactions: [],
            budgets: [budget(10_000, categoryId: "rent", ownerId: "a")],
            categories: categories,
            ownerIDs: ["a"],
            month: month
        )
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?.id, "rent")
        XCTAssertEqual(rows.first?.spentMinor, 0)
        XCTAssertEqual(rows.first?.limitMinor, 10_000)
    }

    func testOtherMonthsAndIncomeAreIgnored() {
        let lastMonth = Calendar.current.date(byAdding: .month, value: -1, to: now)!
        let transactions = [
            transaction(50_000, ownerId: "a", date: lastMonth),
            transaction(90_000, type: .income, ownerId: "a")
        ]
        let rows = CategorySummaryEngine.rows(
            transactions: transactions,
            budgets: [],
            categories: categories,
            ownerIDs: ["a"],
            month: month
        )
        XCTAssertTrue(rows.isEmpty)
    }
}
