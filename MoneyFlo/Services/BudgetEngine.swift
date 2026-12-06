import Foundation

struct BudgetProgress: Identifiable, Equatable {
    var id: String { budget.id }
    let budget: MonthlyBudget
    let category: Category?
    let spentMinor: Int

    var remainingMinor: Int { budget.limitMinor - spentMinor }
    var overspendMinor: Int { max(spentMinor - budget.limitMinor, 0) }
    var isOverBudget: Bool { spentMinor > budget.limitMinor }
    var percentUsed: Double { Money.percentUsed(spentMinor: spentMinor, limitMinor: budget.limitMinor) }
}

struct HouseholdBudgetProgress: Identifiable, Equatable {
    var id: String { "\(month)_\(categoryId)" }
    let month: String
    let categoryId: String
    let categoryName: String
    let limitMinor: Int
    let spentMinor: Int

    var remainingMinor: Int { limitMinor - spentMinor }
    var overspendMinor: Int { max(spentMinor - limitMinor, 0) }
    var isOverBudget: Bool { spentMinor > limitMinor }
    var percentUsed: Double { Money.percentUsed(spentMinor: spentMinor, limitMinor: limitMinor) }
}

enum BudgetEngine {
    static func spentMinor(
        for budget: MonthlyBudget,
        transactions: [Transaction],
        calendar: Calendar = .current
    ) -> Int {
        transactions
            .filter { transaction in
                transaction.type == .expense
                    && transaction.ownerId == budget.ownerId
                    && transaction.categoryId == budget.categoryId
                    && Money.monthKey(for: transaction.date, calendar: calendar) == budget.month
            }
            .reduce(0) { $0 + $1.baseAmountMinor }
    }

    static func personalProgress(
        budgets: [MonthlyBudget],
        transactions: [Transaction],
        categories: [Category],
        month: String? = nil
    ) -> [BudgetProgress] {
        let categoryLookup = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })
        return budgets
            .filter { month == nil || $0.month == month }
            .map { budget in
                BudgetProgress(
                    budget: budget,
                    category: categoryLookup[budget.categoryId],
                    spentMinor: spentMinor(for: budget, transactions: transactions)
                )
            }
            .sorted { ($0.category?.name ?? "") < ($1.category?.name ?? "") }
    }

    static func householdProgress(
        budgets: [MonthlyBudget],
        transactions: [Transaction],
        categories: [Category],
        month: String
    ) -> [HouseholdBudgetProgress] {
        let categoryLookup = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })
        let monthBudgets = budgets.filter { $0.month == month }

        let grouped = Dictionary(grouping: monthBudgets, by: \.categoryId)
        return grouped.map { categoryId, categoryBudgets in
            let relevantOwnerIDs = Set(categoryBudgets.map(\.ownerId))
            let spent = transactions
                .filter { transaction in
                    transaction.type == .expense
                        && transaction.categoryId == categoryId
                        && relevantOwnerIDs.contains(transaction.ownerId)
                        && Money.monthKey(for: transaction.date) == month
                }
                .reduce(0) { $0 + $1.baseAmountMinor }

            return HouseholdBudgetProgress(
                month: month,
                categoryId: categoryId,
                categoryName: categoryLookup[categoryId]?.name ?? "Unknown",
                limitMinor: categoryBudgets.reduce(0) { $0 + $1.limitMinor },
                spentMinor: spent
            )
        }
        .sorted { $0.categoryName < $1.categoryName }
    }
}
