import Foundation

protocol ExchangeRateProviding {
    func quote(
        from: CurrencyCode,
        to: CurrencyCode,
        manualOverrides: [String: ManualRateOverride]
    ) async throws -> ExchangeRateQuote
}

final class ExchangeRateService: ExchangeRateProviding {
    private struct CachedRate {
        let rate: Decimal
        let effectiveDate: Date?
        let fetchedAt: Date
    }

    private let session: URLSession
    private var cache: [String: CachedRate] = [:]
    private let cacheLifetime: TimeInterval = 60 * 60 * 24

    init(session: URLSession = .shared) {
        self.session = session
    }

    func quote(
        from: CurrencyCode,
        to: CurrencyCode,
        manualOverrides: [String: ManualRateOverride]
    ) async throws -> ExchangeRateQuote {
        if from == to {
            return .identity(from)
        }

        let key = pairKey(from: from, to: to)
        if let override = manualOverrides[key],
           let rate = Money.decimalRate(override.rate) {
            return ExchangeRateQuote(
                from: from,
                to: to,
                rate: rate,
                source: .manual,
                effectiveDate: override.updatedAt,
                fetchedAt: override.updatedAt
            )
        }

        if let cached = cache[key],
           Date().timeIntervalSince(cached.fetchedAt) < cacheLifetime {
            return ExchangeRateQuote(
                from: from,
                to: to,
                rate: cached.rate,
                source: .automatic,
                effectiveDate: cached.effectiveDate,
                fetchedAt: cached.fetchedAt,
                stale: false
            )
        }

        do {
            let fetched = try await fetchRate(from: from, to: to)
            cache[key] = CachedRate(rate: fetched.rate, effectiveDate: fetched.effectiveDate, fetchedAt: fetched.fetchedAt)
            return fetched
        } catch {
            if let cached = cache[key] {
                return ExchangeRateQuote(
                    from: from,
                    to: to,
                    rate: cached.rate,
                    source: .automatic,
                    effectiveDate: cached.effectiveDate,
                    fetchedAt: cached.fetchedAt,
                    stale: true
                )
            }
            throw error
        }
    }

    private func fetchRate(from: CurrencyCode, to: CurrencyCode) async throws -> ExchangeRateQuote {
        var components = URLComponents(string: "https://api.frankfurter.app/latest")
        components?.queryItems = [
            URLQueryItem(name: "from", value: from.rawValue),
            URLQueryItem(name: "to", value: to.rawValue)
        ]
        guard let url = components?.url else { throw ExchangeRateError.invalidPair }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw ExchangeRateError.network
        }

        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw ExchangeRateError.network
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rates = json["rates"] as? [String: Any],
              let rawRate = rates[to.rawValue] as? NSNumber else {
            throw ExchangeRateError.invalidResponse
        }

        let rate = NSDecimalNumber(decimal: rawRate.decimalValue).decimalValue
        guard rate > 0 else { throw ExchangeRateError.invalidResponse }

        var effectiveDate: Date?
        if let dateString = json["date"] as? String {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
            effectiveDate = formatter.date(from: dateString)
        }

        return ExchangeRateQuote(
            from: from,
            to: to,
            rate: rate,
            source: .automatic,
            effectiveDate: effectiveDate,
            fetchedAt: Date(),
            stale: false
        )
    }

    private func pairKey(from: CurrencyCode, to: CurrencyCode) -> String {
        "\(from.rawValue)_\(to.rawValue)"
    }
}
