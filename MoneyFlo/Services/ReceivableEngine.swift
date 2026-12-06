import Foundation

enum ReceivableEngine {
    static func receivedMinor(
        for receivable: Receivable,
        payments: [ReceivablePayment]
    ) -> Int {
        payments
            .filter { $0.receivableId == receivable.id }
            .reduce(0) { $0 + $1.amountMinor }
    }

    static func outstandingMinor(
        for receivable: Receivable,
        payments: [ReceivablePayment]
    ) -> Int {
        max(0, receivable.amountMinor - receivedMinor(for: receivable, payments: payments))
    }

    static func isSettled(
        _ receivable: Receivable,
        payments: [ReceivablePayment]
    ) -> Bool {
        outstandingMinor(for: receivable, payments: payments) == 0
    }
}
