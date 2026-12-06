import Foundation

struct Loan: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var balanceMinor: Int
    var annualRate: String?
    var ownerId: String
    var status: LoanStatus
    var createdAt: Date
    var updatedAt: Date

    var annualRateDecimal: Decimal {
        guard let annualRate, let value = Money.decimalRate(annualRate) else { return 0 }
        return value
    }
}

struct LoanPayment: Codable, Identifiable, Equatable {
    var id: String
    var loanId: String
    /// Payment amount in the household base currency.
    var amountMinor: Int
    var date: Date
    /// The account the payment was taken from, when linked.
    var accountId: String? = nil
    /// The debit in the linked account's currency.
    var accountAmountMinor: Int? = nil
    var accountCurrency: CurrencyCode? = nil
    /// Base → account currency rate locked when the payment was saved.
    var lockedRate: String? = nil
    var rateSource: RateSource? = nil
    var rateTimestamp: Date? = nil
    /// The linked account adjustment, used to reverse/reapply the debit.
    var adjustmentId: String? = nil
    var ownerId: String
    var createdAt: Date
}
