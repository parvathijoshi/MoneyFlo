import Foundation

enum BillRecurrence: String, Codable, CaseIterable, Identifiable, Sendable {
    case monthly
    case once

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .monthly: return "Monthly"
        case .once: return "One-time"
        }
    }
}

/// A household bill to pay, shared by both members. Amounts are stored in the
/// household base currency.
struct Bill: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var amountMinor: Int
    /// Anchor date for the schedule. For monthly bills only the day of month
    /// matters; for one-time bills this is the single due date.
    var dueDate: Date
    var recurrence: BillRecurrence
    var categoryId: String
    var accountId: String
    /// How many days before the due date a reminder is sent (0 = on the day).
    var reminderDaysBefore: Int
    var remindersEnabled: Bool
    var ownerId: String
    var createdAt: Date
    var updatedAt: Date
}

/// A single occurrence of a bill that has been paid. Monthly bills get one
/// payment per month; one-time bills get at most one.
struct BillPayment: Codable, Identifiable, Equatable {
    var id: String
    var billId: String
    /// Identifies the due occurrence this payment settles: "yyyy-MM" for
    /// monthly bills, "yyyy-MM-dd" for one-time bills.
    var periodKey: String
    var dueDate: Date
    var amountMinor: Int
    var paidById: String
    var paidAt: Date
    /// The expense transaction recorded in the ledger for this payment.
    var transactionId: String?
    /// Mirrors paidById so Firestore rules can scope writes per member.
    var ownerId: String
    var createdAt: Date
}
