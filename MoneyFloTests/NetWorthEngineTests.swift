import XCTest
@testable import MoneyFlo

final class NetWorthEngineTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    func testAlreadyAtTarget() {
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6))!
        let plan = NetWorthEngine.plan(
            netWorthMinor: 120_000_000,
            monthlySavingsMinor: 500_000,
            from: start,
            calendar: calendar
        )
        XCTAssertEqual(plan.remainingMinor, 0)
        XCTAssertEqual(plan.monthsNeeded, 0)
        XCTAssertEqual(plan.projectedDate, start)
    }

    func testPositiveSavingsProjectsLinearMonths() {
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6))!
        // 400k net worth, 10k saved/month → 60 months to 1M.
        let plan = NetWorthEngine.plan(
            netWorthMinor: 40_000_000,
            monthlySavingsMinor: 1_000_000,
            from: start,
            calendar: calendar
        )
        XCTAssertEqual(plan.remainingMinor, 60_000_000)
        XCTAssertEqual(plan.monthsNeeded, 60)
        XCTAssertEqual(
            plan.projectedDate,
            calendar.date(from: DateComponents(year: 2031, month: 12, day: 6))
        )
    }

    func testRoundingUpPartialMonth() {
        let plan = NetWorthEngine.plan(
            netWorthMinor: 0,
            monthlySavingsMinor: 3_000_000,
            from: Date(),
            calendar: calendar
        )
        // 100,000,000 / 3,000,000 = 33.3 → 34 months.
        XCTAssertEqual(plan.monthsNeeded, 34)
    }

    func testNoSavingsMeansNoProjection() {
        let plan = NetWorthEngine.plan(
            netWorthMinor: 10_000_000,
            monthlySavingsMinor: 0,
            from: Date(),
            calendar: calendar
        )
        XCTAssertNil(plan.monthsNeeded)
        XCTAssertNil(plan.projectedDate)
        XCTAssertEqual(plan.remainingMinor, 90_000_000)
    }

    func testNegativeSavingsMeansNoProjection() {
        let plan = NetWorthEngine.plan(
            netWorthMinor: 10_000_000,
            monthlySavingsMinor: -200_000,
            from: Date(),
            calendar: calendar
        )
        XCTAssertNil(plan.monthsNeeded)
    }

    func testDurationText() {
        XCTAssertEqual(NetWorthEngine.durationText(months: 1), "1 month")
        XCTAssertEqual(NetWorthEngine.durationText(months: 12), "1 year")
        XCTAssertEqual(NetWorthEngine.durationText(months: 13), "1 year 1 month")
        XCTAssertEqual(NetWorthEngine.durationText(months: 25), "2 years 1 month")
    }
}
