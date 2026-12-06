import Foundation

struct LoanPayoffProjection: Equatable {
    var projectedMonths: Int?
    var projectedDate: Date?
    var neverPaysOff: Bool
    var minimumMonthlyContributionMinor: Int?

    static let never = LoanPayoffProjection(
        projectedMonths: nil,
        projectedDate: nil,
        neverPaysOff: true,
        minimumMonthlyContributionMinor: nil
    )
}

enum LoanPlanner {
    static func requiredMonthlyPaymentMinor(
        balanceMinor: Int,
        annualRate: Decimal,
        months: Int
    ) -> Int {
        guard balanceMinor > 0, months > 0 else { return 0 }
        let principal = Money.decimal(minor: balanceMinor)
        let monthlyRate = annualRate / 1_200

        let payment: Decimal
        if monthlyRate == 0 {
            payment = principal / Decimal(months)
        } else {
            var growth = Decimal(1)
            for _ in 0..<months {
                growth *= (1 + monthlyRate)
            }
            let denominator = growth - 1
            guard denominator != 0 else { return 0 }
            payment = principal * monthlyRate * growth / denominator
        }

        return Money.minorUnits(Money.ceilToCents(payment))
    }

    static func requiredMonthlyForTarget(loans: [Loan], targetMonths: Int) -> Int {
        loans
            .filter { $0.status == .active && $0.balanceMinor > 0 }
            .reduce(0) { total, loan in
                total + requiredMonthlyPaymentMinor(
                    balanceMinor: loan.balanceMinor,
                    annualRate: loan.annualRateDecimal,
                    months: targetMonths
                )
            }
    }

    static func projection(
        loans: [Loan],
        monthlyContributionMinor: Int,
        startDate: Date = Date()
    ) -> LoanPayoffProjection {
        let activeLoans = loans.filter { $0.balanceMinor > 0 }
        guard !activeLoans.isEmpty else {
            return LoanPayoffProjection(projectedMonths: 0, projectedDate: startDate, neverPaysOff: false, minimumMonthlyContributionMinor: 0)
        }
        guard monthlyContributionMinor > 0 else {
            return .never
        }

        var balances = activeLoans.map { Money.decimal(minor: $0.balanceMinor) }
        let rates = activeLoans.map { $0.annualRateDecimal / 1_200 }
        let order = rates.indices.sorted { rates[$0] > rates[$1] }

        let maximumMonths = 1_200
        for month in 1...maximumMonths {
            var totalInterest: Decimal = 0
            for index in balances.indices where balances[index] > 0 {
                let interest = balances[index] * rates[index]
                totalInterest += interest
                balances[index] += interest
            }

            let outstandingBeforePayment = balances.reduce(0, +)
            if outstandingBeforePayment <= 0 {
                return LoanPayoffProjection(
                    projectedMonths: month - 1,
                    projectedDate: Money.date(byAddingMonths: month - 1, to: startDate),
                    neverPaysOff: false,
                    minimumMonthlyContributionMinor: 0
                )
            }

            let payment = Money.decimal(minor: monthlyContributionMinor)
            if payment <= totalInterest {
                return LoanPayoffProjection(
                    projectedMonths: nil,
                    projectedDate: nil,
                    neverPaysOff: true,
                    minimumMonthlyContributionMinor: Money.minorUnits(Money.ceilToCents(totalInterest)) + 1
                )
            }

            var remainingPayment = payment
            for index in order where remainingPayment > 0 {
                let amount = min(balances[index], remainingPayment)
                balances[index] -= amount
                remainingPayment -= amount
            }

            if balances.allSatisfy({ $0 <= 0 }) {
                return LoanPayoffProjection(
                    projectedMonths: month,
                    projectedDate: Money.date(byAddingMonths: month, to: startDate),
                    neverPaysOff: false,
                    minimumMonthlyContributionMinor: nil
                )
            }
        }

        return LoanPayoffProjection(
            projectedMonths: nil,
            projectedDate: nil,
            neverPaysOff: true,
            minimumMonthlyContributionMinor: nil
        )
    }
}
