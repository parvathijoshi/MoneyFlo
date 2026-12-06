import XCTest
@testable import MoneyFlo

final class BillEngineTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func makeBill(
        recurrence: BillRecurrence = .monthly,
        dueDate: Date,
        reminderDaysBefore: Int = 3,
        remindersEnabled: Bool = true
    ) -> Bill {
        Bill(
            id: "bill-1",
            name: "Rent",
            amountMinor: 150_000,
            dueDate: dueDate,
            recurrence: recurrence,
            categoryId: "rent",
            accountId: "checking",
            reminderDaysBefore: reminderDaysBefore,
            remindersEnabled: remindersEnabled,
            ownerId: "member-a",
            createdAt: dueDate,
            updatedAt: dueDate
        )
    }

    private func payment(for bill: Bill, dueDate: Date) -> BillPayment {
        BillPayment(
            id: UUID().uuidString,
            billId: bill.id,
            periodKey: BillEngine.periodKey(for: dueDate, recurrence: bill.recurrence, calendar: calendar),
            dueDate: dueDate,
            amountMinor: bill.amountMinor,
            paidById: "member-a",
            paidAt: dueDate,
            transactionId: nil,
            ownerId: "member-a",
            createdAt: dueDate
        )
    }

    func testMonthlyUnpaidOccurrenceIsOverdue() {
        let bill = makeBill(dueDate: date(2026, 11, 15))
        let today = date(2026, 12, 6)
        let due = BillEngine.currentDueDate(for: bill, payments: [], today: today, calendar: calendar)
        XCTAssertEqual(calendar.startOfDay(for: due), date(2026, 11, 15))
        XCTAssertEqual(BillEngine.status(for: bill, payments: [], today: today, calendar: calendar), .overdue)
    }

    func testMonthlyPaidOccurrenceAdvancesToNextMonth() {
        let bill = makeBill(dueDate: date(2026, 11, 15))
        let paid = payment(for: bill, dueDate: date(2026, 11, 15))
        let today = date(2026, 12, 6)
        let due = BillEngine.currentDueDate(for: bill, payments: [paid], today: today, calendar: calendar)
        XCTAssertEqual(calendar.startOfDay(for: due), date(2026, 12, 15))
        XCTAssertEqual(BillEngine.status(for: bill, payments: [paid], today: today, calendar: calendar), .upcoming)
    }

    func testMonthlyDueSoonWithinReminderWindow() {
        let bill = makeBill(dueDate: date(2026, 12, 15), reminderDaysBefore: 3)
        let today = date(2026, 12, 13)
        XCTAssertEqual(BillEngine.status(for: bill, payments: [], today: today, calendar: calendar), .dueSoon)
    }

    func testMonthlyDueDayClampsToLastDayOfMonth() {
        let bill = makeBill(dueDate: date(2026, 1, 31))
        let today = date(2026, 2, 1)
        let due = BillEngine.currentDueDate(for: bill, payments: [], today: today, calendar: calendar)
        XCTAssertEqual(calendar.startOfDay(for: due), date(2026, 1, 31))

        let januaryPaid = payment(for: bill, dueDate: date(2026, 1, 31))
        let nextDue = BillEngine.currentDueDate(
            for: bill,
            payments: [januaryPaid],
            today: today,
            calendar: calendar
        )
        XCTAssertEqual(calendar.startOfDay(for: nextDue), date(2026, 2, 28))
    }

    func testMonthlyBillStartingInFutureMonth() {
        let bill = makeBill(dueDate: date(2027, 1, 15))
        let due = BillEngine.currentDueDate(
            for: bill,
            payments: [],
            today: date(2026, 12, 6),
            calendar: calendar
        )
        XCTAssertEqual(calendar.startOfDay(for: due), date(2027, 1, 15))
    }

    func testMonthlyAllOccurrencesThroughCurrentMonthPaid() {
        let bill = makeBill(dueDate: date(2026, 10, 15))
        let payments = [
            payment(for: bill, dueDate: date(2026, 10, 15)),
            payment(for: bill, dueDate: date(2026, 11, 15)),
            payment(for: bill, dueDate: date(2026, 12, 15))
        ]
        let due = BillEngine.currentDueDate(
            for: bill,
            payments: payments,
            today: date(2026, 12, 20),
            calendar: calendar
        )
        XCTAssertEqual(calendar.startOfDay(for: due), date(2027, 1, 15))
    }

    func testOneTimeBillShowsPaidAfterPayment() {
        let bill = makeBill(recurrence: .once, dueDate: date(2026, 12, 20))
        let paid = payment(for: bill, dueDate: date(2026, 12, 20))
        XCTAssertEqual(
            BillEngine.status(for: bill, payments: [paid], today: date(2026, 12, 6), calendar: calendar),
            .paid
        )
    }

    func testReminderDateIsNineAMDaysBeforeDue() {
        let bill = makeBill(dueDate: date(2026, 12, 15), reminderDaysBefore: 3)
        let reminder = BillEngine.reminderDate(for: bill, dueDate: date(2026, 12, 15), calendar: calendar)
        XCTAssertEqual(reminder, calendar.date(
            from: DateComponents(year: 2026, month: 12, day: 12, hour: 9, minute: 0)
        ))
    }
}
