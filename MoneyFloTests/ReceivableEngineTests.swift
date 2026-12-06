import XCTest
@testable import MoneyFlo

final class ReceivableEngineTests: XCTestCase {
    private let now = Date()

    private var receivable: Receivable {
        Receivable(
            id: "r1",
            name: "Alex — dinner split",
            amountMinor: 20_000,
            date: now,
            note: nil,
            status: .active,
            ownerId: "a",
            createdAt: now,
            updatedAt: now
        )
    }

    private func payment(_ amountMinor: Int, id: String = UUID().uuidString) -> ReceivablePayment {
        ReceivablePayment(
            id: id,
            receivableId: "r1",
            amountMinor: amountMinor,
            date: now,
            note: nil,
            ownerId: "a",
            createdAt: now
        )
    }

    func testNoPaymentsMeansFullAmountOutstanding() {
        XCTAssertEqual(
            ReceivableEngine.outstandingMinor(for: receivable, payments: []),
            20_000
        )
        XCTAssertFalse(ReceivableEngine.isSettled(receivable, payments: []))
    }

    func testPartialPaymentsReduceOutstanding() {
        let payments = [payment(5_000), payment(7_500)]
        XCTAssertEqual(ReceivableEngine.receivedMinor(for: receivable, payments: payments), 12_500)
        XCTAssertEqual(
            ReceivableEngine.outstandingMinor(for: receivable, payments: payments),
            7_500
        )
    }

    func testFullPaymentSettles() {
        XCTAssertTrue(
            ReceivableEngine.isSettled(receivable, payments: [payment(20_000)])
        )
    }

    func testOverpaymentClampsToZero() {
        XCTAssertEqual(
            ReceivableEngine.outstandingMinor(for: receivable, payments: [payment(25_000)]),
            0
        )
    }

    func testOtherReceivablePaymentsAreIgnored() {
        var other = payment(20_000)
        other.receivableId = "r2"
        XCTAssertEqual(
            ReceivableEngine.outstandingMinor(for: receivable, payments: [other]),
            20_000
        )
    }
}
