import Foundation

struct Transaction: Codable, Identifiable, Equatable {
    var id: String
    var type: EntryType
    var amountMinor: Int
    var date: Date
    var accountId: String
    var categoryId: String
    var description: String
    var note: String?
    var ownerId: String
    var baseCurrency: CurrencyCode
    var lockedRate: String
    var baseAmountMinor: Int
    var rateSource: RateSource
    var rateTimestamp: Date
    var createdAt: Date
    var updatedAt: Date
}
