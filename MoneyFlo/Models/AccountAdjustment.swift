import Foundation

/// A non-income, non-spending cash movement that changes an account balance.
/// Used to keep real account balances in sync with other household features,
/// such as receiving money owed back or paying down a loan principal.
struct AccountAdjustment: Codable, Identifiable, Equatable {
    var id: String
    var accountId: String
    /// Signed amount: positive increases the account balance, negative reduces it.
    var amountMinor: Int
    var date: Date
    var note: String?
    var ownerId: String
    var createdAt: Date
}
