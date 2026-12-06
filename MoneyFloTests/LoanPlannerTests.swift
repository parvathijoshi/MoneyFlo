import XCTest
@testable import MoneyFlo

final class LoanPlannerTests: XCTestCase {
    private func loan(balance: Int, rate: String?) -> Loan {
        Loan(
            id: UUID().uuidString,
            name: "Loan",
            balanceMinor: balance,
            annualRate: rate,
            ownerId: "a",
            status: .active,
            createdAt: Date(),
            updatedAt: Date()
        )
    }

    func testAmortizedPayment() {
        let payment = LoanPlanner.requiredMonthlyPaymentMinor(
            balanceMinor: 120_000,
            annualRate: Decimal(string: "12")!,
            months: 12
        )
        XCTAssertEqual(payment, 10_662)
    }

    func testZeroInterestPayment() {
        let payment = LoanPlanner.requiredMonthlyPaymentMinor(
            balanceMinor: 120_000,
            annualRate: 0,
            months: 12
        )
        XCTAssertEqual(payment, 10_000)
    }

    func testProjectionWithAvalanche() {
        let projection = LoanPlanner.projection(
            loans: [loan(balance: 120_000, rate: "12")],
            monthlyContributionMinor: 20_000
        )
        XCTAssertFalse(projection.neverPaysOff)
        XCTAssertEqual(projection.projectedMonths, 7)
        XCTAssertNotNil(projection.projectedDate)
    }

    func testInsufficientContributionNeverPaysOff() {
        let projection = LoanPlanner.projection(
            loans: [loan(balance: 120_000, rate: "12")],
            monthlyContributionMinor: 1_000
        )
        XCTAssertTrue(projection.neverPaysOff)
        XCTAssertNotNil(projection.minimumMonthlyContributionMinor)
        XCTAssertGreaterThan(projection.minimumMonthlyContributionMinor ?? 0, 1_000)
    }
}
