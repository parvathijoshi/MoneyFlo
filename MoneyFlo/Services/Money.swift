import Foundation

enum Money {
    private static let rateLocale = Locale(identifier: "en_US_POSIX")

    static func roundToCents(_ value: Decimal) -> Decimal {
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, 2, .plain)
        return result
    }

    static func ceilToCents(_ value: Decimal) -> Decimal {
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, 2, .up)
        return result
    }

    static func minorUnits(_ value: Decimal) -> Int {
        NSDecimalNumber(decimal: roundToCents(value))
            .multiplying(by: NSDecimalNumber(value: 100))
            .intValue
    }

    static func decimal(minor: Int) -> Decimal {
        Decimal(minor) / 100
    }

    static func convertedMinorUnits(amountMinor: Int, rate: Decimal) -> Int {
        minorUnits(decimal(minor: amountMinor) * rate)
    }

    static func decimalRate(_ string: String) -> Decimal? {
        guard !string.isEmpty else { return nil }
        return Decimal(string: string, locale: rateLocale)
    }

    static func rateString(_ value: Decimal) -> String {
        NSDecimalNumber(decimal: value).stringValue
    }

    static func percentUsed(spentMinor: Int, limitMinor: Int) -> Double {
        guard limitMinor > 0 else { return 0 }
        return Double(spentMinor) / Double(limitMinor)
    }

    static func formatted(minor: Int, currency: CurrencyCode) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency.rawValue
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 2
        // INR keeps its lakh grouping; other currencies use standard grouping
        // and the "CA$" / "€" disambiguating symbols.
        formatter.locale = currency == .INR
            ? Locale(identifier: "en_IN")
            : Locale(identifier: "en_US")
        return formatter.string(from: NSDecimalNumber(decimal: decimal(minor: minor)))
            ?? "\(currency.rawValue) \(decimal(minor: minor))"
    }

    static func monthKey(for date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month], from: date)
        let year = components.year ?? 1970
        let month = components.month ?? 1
        return String(format: "%04d-%02d", year, month)
    }

    static func monthStart(from key: String) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 2,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              (1...12).contains(month) else { return nil }
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1
        return Calendar.current.date(from: components)
    }

    static func monthsBetween(start: Date, end: Date, calendar: Calendar = .current) -> Int {
        let startComponents = calendar.dateComponents([.year, .month], from: start)
        let endComponents = calendar.dateComponents([.year, .month], from: end)
        guard let startDate = calendar.date(from: startComponents),
              let endDate = calendar.date(from: endComponents) else { return 0 }
        return calendar.dateComponents([.month], from: startDate, to: endDate).month ?? 0
    }

    static func date(byAddingMonths months: Int, to date: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .month, value: months, to: date) ?? date
    }
}
