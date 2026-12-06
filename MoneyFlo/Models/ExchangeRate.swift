import Foundation

struct ExchangeRateQuote: Equatable, Sendable {
    var from: CurrencyCode
    var to: CurrencyCode
    var rate: Decimal
    var source: RateSource
    var effectiveDate: Date?
    var fetchedAt: Date
    var stale: Bool = false

    static func identity(_ currency: CurrencyCode) -> ExchangeRateQuote {
        ExchangeRateQuote(
            from: currency,
            to: currency,
            rate: 1,
            source: .automatic,
            effectiveDate: Date(),
            fetchedAt: Date(),
            stale: false
        )
    }
}

enum ExchangeRateError: LocalizedError {
    case invalidPair
    case network
    case invalidResponse
    case noRateAvailable
    case unsupported

    var errorDescription: String? {
        switch self {
        case .invalidPair: return "The selected currencies cannot be converted."
        case .network: return "Exchange rates are unavailable. Check your connection or enter a rate manually."
        case .invalidResponse: return "The exchange-rate service returned an invalid response."
        case .noRateAvailable: return "No exchange rate is available for this currency pair."
        case .unsupported: return "This currency pair is not supported."
        }
    }
}
