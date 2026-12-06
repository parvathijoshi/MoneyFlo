import Foundation

struct MillionPlan: Equatable {
    var targetMinor: Int
    var remainingMinor: Int
    var monthlySavingsMinor: Int
    /// Nil when current habits do not grow net worth.
    var monthsNeeded: Int?
    var projectedDate: Date?
}

enum NetWorthEngine {
    static let millionMajorUnits = 1_000_000

    /// Projects the time needed to reach one million (major units) in the
    /// member's display currency, assuming the current monthly net saving rate
    /// continues linearly (no investment returns).
    static func plan(
        netWorthMinor: Int,
        monthlySavingsMinor: Int,
        from date: Date = Date(),
        calendar: Calendar = .current
    ) -> MillionPlan {
        let targetMinor = millionMajorUnits * 100
        let remaining = max(0, targetMinor - netWorthMinor)

        guard remaining > 0 else {
            return MillionPlan(
                targetMinor: targetMinor,
                remainingMinor: 0,
                monthlySavingsMinor: monthlySavingsMinor,
                monthsNeeded: 0,
                projectedDate: date
            )
        }
        guard monthlySavingsMinor > 0 else {
            return MillionPlan(
                targetMinor: targetMinor,
                remainingMinor: remaining,
                monthlySavingsMinor: monthlySavingsMinor,
                monthsNeeded: nil,
                projectedDate: nil
            )
        }

        let months = Int(ceil(Double(remaining) / Double(monthlySavingsMinor)))
        let projected = calendar.date(byAdding: .month, value: months, to: date)
        return MillionPlan(
            targetMinor: targetMinor,
            remainingMinor: remaining,
            monthlySavingsMinor: monthlySavingsMinor,
            monthsNeeded: months,
            projectedDate: projected
        )
    }

    static func durationText(months: Int) -> String {
        let years = months / 12
        let remainder = months % 12
        switch (years, remainder) {
        case (0, let months):
            return "\(months) month\(months == 1 ? "" : "s")"
        case (let years, 0):
            return "\(years) year\(years == 1 ? "" : "s")"
        case (let years, let months):
            return "\(years) year\(years == 1 ? "" : "s") \(months) month\(months == 1 ? "" : "s")"
        }
    }
}
