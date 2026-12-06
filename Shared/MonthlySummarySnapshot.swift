import Foundation

/// Lightweight monthly summary shared with the Home Screen widget through an
/// app group. The widget never talks to Firebase directly.
struct MonthlySummarySnapshot: Codable, Equatable {
    var monthKey: String
    var monthLabel: String
    var scopeLabel: String
    var incomeMinor: Int
    var expensesMinor: Int
    var netMinor: Int
    var currencyCode: String
    /// Number of categories that have exceeded their monthly limit.
    var overBudgetCount: Int? = nil
    var updatedAt: Date

    static let appGroupID = "group.com.parvathijoshi.moneyflo"
    private static let storageKey = "moneyflo.monthlySummary.snapshot.v1"

    static func load() -> MonthlySummarySnapshot? {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let data = defaults.data(forKey: storageKey) else {
            return nil
        }
        return try? JSONDecoder().decode(MonthlySummarySnapshot.self, from: data)
    }

    func save() {
        guard let defaults = UserDefaults(suiteName: Self.appGroupID),
              let data = try? JSONEncoder().encode(self) else {
            return
        }
        defaults.set(data, forKey: Self.storageKey)
    }
}
