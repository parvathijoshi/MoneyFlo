import Foundation

struct Transfer: Codable, Identifiable, Equatable {
    var id: String
    var sourceAccountId: String
    var destinationAccountId: String
    var sourceAmountMinor: Int
    var sourceCurrency: CurrencyCode
    var destinationAmountMinor: Int
    var destinationCurrency: CurrencyCode
    var lockedRate: String
    var rateSource: RateSource
    var rateTimestamp: Date
    var date: Date
    var note: String?
    var ownerId: String
    var createdAt: Date
    var updatedAt: Date
}
