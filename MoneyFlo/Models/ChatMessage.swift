import Foundation

enum ChatMessageKind: String, Codable, Equatable {
    case text
    case receipt
}

enum ChatActionStatus: String, Codable, Equatable {
    case none
    case pending
    case confirmed
    case dismissed
}

struct ChatTransactionDraft: Codable, Equatable {
    var type: EntryType
    var amountMinor: Int
    var accountId: String
    var categoryId: String
    var date: Date
    var description: String
}

/// A private, per-member money-chat message. Chat documents live under the
/// member's own Firestore path and are readable only by that member. Receipt
/// images stay on the device that captured them.
struct ChatMessage: Codable, Identifiable, Equatable {
    var id: String
    var ownerId: String
    var text: String
    var kind: ChatMessageKind
    /// Local-only receipt filename. Other devices show a placeholder.
    var receiptFilename: String?
    var createdAt: Date
    var draft: ChatTransactionDraft?
    var actionStatus: ChatActionStatus
    var transactionId: String?
}
