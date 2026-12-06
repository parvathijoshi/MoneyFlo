import Foundation

enum BillStatus: String, Equatable, Sendable {
    case upcoming
    case dueSoon
    case overdue
    case paid

    var label: String {
        switch self {
        case .upcoming: return "Upcoming"
        case .dueSoon: return "Due soon"
        case .overdue: return "Overdue"
        case .paid: return "Paid"
        }
    }
}

enum BillEngine {
    /// The next unpaid occurrence of a bill. Monthly bills walk forward from
    /// the anchor date, skipping months that already have a payment; one-time
    /// bills always keep their single due date.
    static func currentDueDate(
        for bill: Bill,
        payments: [BillPayment],
        today: Date = Date(),
        calendar: Calendar = .current
    ) -> Date {
        let dueDate = calendar.startOfDay(for: bill.dueDate)
        switch bill.recurrence {
        case .once:
            return dueDate
        case .monthly:
            let paidKeys = Set(
                payments
                    .filter { $0.billId == bill.id }
                    .map(\.periodKey)
            )
            let anchorDay = calendar.component(.day, from: dueDate)
            let todayStart = calendar.startOfDay(for: today)
            var monthStart = self.monthStart(containing: dueDate, calendar: calendar)
            let currentMonthStart = self.monthStart(containing: todayStart, calendar: calendar)
            // A schedule starting in a future month has no earlier occurrences.
            if monthStart > currentMonthStart {
                return occurrenceDate(inMonthStarting: monthStart, anchorDay: anchorDay, calendar: calendar)
            }
            var iterations = 0
            while monthStart <= currentMonthStart && iterations < 600 {
                let occurrence = occurrenceDate(inMonthStarting: monthStart, anchorDay: anchorDay, calendar: calendar)
                if !paidKeys.contains(periodKey(for: occurrence, recurrence: .monthly, calendar: calendar)) {
                    return occurrence
                }
                monthStart = calendar.date(byAdding: .month, value: 1, to: monthStart) ?? monthStart
                iterations += 1
            }
            // Everything up to the current month is paid; the next occurrence is
            // the one in the month the walker stopped at.
            return occurrenceDate(inMonthStarting: monthStart, anchorDay: anchorDay, calendar: calendar)
        }
    }

    /// Identifier of the due occurrence this date belongs to.
    static func periodKey(
        for dueDate: Date,
        recurrence: BillRecurrence,
        calendar: Calendar = .current
    ) -> String {
        switch recurrence {
        case .monthly:
            return Money.monthKey(for: dueDate, calendar: calendar)
        case .once:
            let components = calendar.dateComponents([.year, .month, .day], from: dueDate)
            return String(
                format: "%04d-%02d-%02d",
                components.year ?? 1970,
                components.month ?? 1,
                components.day ?? 1
            )
        }
    }

    static func status(
        for bill: Bill,
        payments: [BillPayment],
        today: Date = Date(),
        calendar: Calendar = .current
    ) -> BillStatus {
        let due = currentDueDate(for: bill, payments: payments, today: today, calendar: calendar)
        if bill.recurrence == .once {
            let key = periodKey(for: due, recurrence: .once, calendar: calendar)
            if payments.contains(where: { $0.billId == bill.id && $0.periodKey == key }) {
                return .paid
            }
        }

        let todayStart = calendar.startOfDay(for: today)
        if due < todayStart {
            return .overdue
        }
        if bill.remindersEnabled {
            let windowStart = calendar.date(
                byAdding: .day,
                value: -max(0, bill.reminderDaysBefore),
                to: due
            ) ?? due
            if todayStart >= calendar.startOfDay(for: windowStart) {
                return .dueSoon
            }
        }
        return .upcoming
    }

    /// 9:00 local time, `reminderDaysBefore` days ahead of the due date.
    static func reminderDate(
        for bill: Bill,
        dueDate: Date,
        calendar: Calendar = .current
    ) -> Date? {
        guard bill.remindersEnabled else { return nil }
        let days = max(0, bill.reminderDaysBefore)
        let dueStart = calendar.startOfDay(for: dueDate)
        guard let day = calendar.date(byAdding: .day, value: -days, to: dueStart) else { return nil }
        return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day)
    }

    // MARK: - Helpers

    private static func monthStart(containing date: Date, calendar: Calendar) -> Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
    }

    private static func occurrenceDate(
        inMonthStarting monthStart: Date,
        anchorDay: Int,
        calendar: Calendar
    ) -> Date {
        let lastDay = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 28
        let day = min(max(anchorDay, 1), lastDay)
        return calendar.date(byAdding: .day, value: day - 1, to: monthStart) ?? monthStart
    }
}
