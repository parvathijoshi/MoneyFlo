import Foundation

struct Account: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var type: AccountType
    var currency: CurrencyCode
    var openingBalanceMinor: Int
    /// Reconciliation delta from setting the current balance to match the bank.
    /// It affects the balance but is never counted as income or spending.
    /// Nil for accounts created before this field existed.
    var adjustmentMinor: Int? = nil
    var ownerId: String
    var createdAt: Date
    var updatedAt: Date
}
