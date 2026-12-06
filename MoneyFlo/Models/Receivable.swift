import Foundation

enum ReceivableStatus: String, Codable, Equatable, Sendable {
    case active
    case settled

    var displayName: String {
        switch self {
        case .active: return "Outstanding"
        case .settled: return "Settled"
        }
    }
}

/// Money the household expects to get back — money lent out, fronted expenses,
/// or reimbursements. Amounts are stored in the household base currency.
struct Receivable: Codable, Identifiable, Equatable {
    var id: String
    /// Who owes you, or what the money was for.
    var name: String
    var amountMinor: Int
    /// When the money went out / is dated.
    var date: Date
    var note: String?
    /// The account the money originally left, when linked. A matching negative
    /// account adjustment is recorded so balances and net worth stay in sync.
    var accountId: String? = nil
    var status: ReceivableStatus
    var ownerId: String
    var createdAt: Date
    var updatedAt: Date
}

/// Money received back against a receivable.
struct ReceivablePayment: Codable, Identifiable, Equatable {
    var id: String
    var receivableId: String
    var amountMinor: Int
    var date: Date
    var note: String?
    /// The account the money was deposited into on the receiving phone.
    var accountId: String? = nil
    var ownerId: String
    var createdAt: Date
}
