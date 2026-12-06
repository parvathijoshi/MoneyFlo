import Foundation

/// A category's spending for a month, compared with the budget limit for the
/// same scope (Me / Partner / Household).
struct CategoryMonthSummary: Identifiable, Equatable {
    var id: String
    var name: String
    var emoji: String
    var spentMinor: Int
    var limitMinor: Int?

    var isOverLimit: Bool {
        guard let limitMinor else { return false }
        return spentMinor > limitMinor
    }

    var progress: Double {
        guard let limitMinor, limitMinor > 0 else { return 0 }
        return Double(spentMinor) / Double(limitMinor)
    }
}

enum CategorySummaryEngine {
    static func rows(
        transactions: [Transaction],
        budgets: [MonthlyBudget],
        categories: [Category],
        ownerIDs: [String],
        month: String
    ) -> [CategoryMonthSummary] {
        let owners = Set(ownerIDs)

        var spentByCategory: [String: Int] = [:]
        for transaction in transactions
        where transaction.type == .expense
            && owners.contains(transaction.ownerId)
            && Money.monthKey(for: transaction.date) == month {
            spentByCategory[transaction.categoryId, default: 0] += transaction.baseAmountMinor
        }

        var limitByCategory: [String: Int] = [:]
        for budget in budgets
        where budget.month == month && owners.contains(budget.ownerId) {
            limitByCategory[budget.categoryId, default: 0] += budget.limitMinor
        }

        let categoryById = Dictionary(
            uniqueKeysWithValues: categories.map { ($0.id, $0) }
        )
        let ids = Set(spentByCategory.keys).union(limitByCategory.keys)

        return ids
            .map { categoryId in
                let category = categoryById[categoryId]
                return CategoryMonthSummary(
                    id: categoryId,
                    name: category.map(CategoryVibes.name(for:)) ?? "Unknown",
                    emoji: category.map(CategoryEmoji.emoji(for:)) ?? "🏷️",
                    spentMinor: spentByCategory[categoryId] ?? 0,
                    limitMinor: limitByCategory[categoryId]
                )
            }
            .sorted { lhs, rhs in
                if lhs.isOverLimit != rhs.isOverLimit { return lhs.isOverLimit }
                if lhs.spentMinor != rhs.spentMinor { return lhs.spentMinor > rhs.spentMinor }
                return lhs.name < rhs.name
            }
    }
}
