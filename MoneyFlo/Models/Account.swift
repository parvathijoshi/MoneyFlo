import Foundation

struct Account: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var type: AccountType
    var currency: CurrencyCode
    var openingBalanceMinor: Int
    /// Balance date. Transactions before this date are assumed to be
    /// included in the opening balance. Nil falls back to createdAt.
    var openingDate: Date? = nil
    /// Reconciliation delta from setting the current balance to match the bank.
    /// It affects the balance but is never counted as income or spending.
    /// Nil for accounts created before this field existed.
    var adjustmentMinor: Int? = nil
    var ownerId: String
    var createdAt: Date
    var updatedAt: Date

    init(
        id: String,
        name: String,
        type: AccountType,
        currency: CurrencyCode,
        openingBalanceMinor: Int,
        openingDate: Date? = nil,
        adjustmentMinor: Int? = nil,
        ownerId: String,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.currency = currency
        self.openingBalanceMinor = openingBalanceMinor
        self.openingDate = openingDate
        self.adjustmentMinor = adjustmentMinor
        self.ownerId = ownerId
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
