import SwiftUI

struct NetWorthView: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    let summary = environment.netWorthSummary()
                    let habit = environment.savingsHabit()
                    let plan = environment.millionPlan()

                    heroCard(summary: summary)
                    roadCard(summary: summary, habit: habit, plan: plan)
                    habitsCard(habit: habit)
                    breakdownCard(summary: summary)
                    connectedCard()
                }
                .padding()
            }
            .themedScreen()
            .navigationTitle(Theme.copy("Glow-Up Meter", "The Empire"))
        }
    }

    private func heroCard(summary: NetWorthSummary) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your bag")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(Money.formatted(minor: summary.netWorthMinor, currency: summary.currency))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .accessibilityIdentifier("netWorthValue")
            HStack(spacing: 16) {
                Label(
                    "Coins \(Money.formatted(minor: summary.assetsMinor, currency: summary.currency))",
                    systemImage: "arrow.up.right"
                )
                .foregroundStyle(Theme.income)
                Label(
                    "Damage \(Money.formatted(minor: summary.liabilitiesMinor, currency: summary.currency))",
                    systemImage: "arrow.down.right"
                )
                .foregroundStyle(Theme.expense)
            }
            .font(.caption)

            if !summary.skippedCurrencies.isEmpty {
                Text("Waiting for exchange rates for \(summary.skippedCurrencies.map(\.rawValue).joined(separator: ", ")). Totals update automatically.")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .themeCard()
    }

    private func roadCard(summary: NetWorthSummary, habit: SavingsHabit, plan: MillionPlan) -> some View {
        let progress = plan.targetMinor > 0
            ? min(max(Double(summary.netWorthMinor) / Double(plan.targetMinor), 0), 1)
            : 0
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Road to 1M")
                    .font(.headline)
                Spacer()
                Text("Target \(Money.formatted(minor: plan.targetMinor, currency: summary.currency))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 16) {
                CuteProgressRing(progress: progress, lineWidth: 13)
                    .frame(width: 104, height: 104)
                    .overlay {
                        VStack(spacing: 1) {
                            Text(percentText(progress))
                                .font(.title3.bold())
                                .foregroundStyle(Theme.primaryDeep)
                            Text("to 1M")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                Text(planMessage(summary: summary, habit: habit, plan: plan))
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text("Linear projection at your current saving rate; no investment returns assumed.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding()
        .themeCard()
    }

    private func percentText(_ progress: Double) -> String {
        let percent = progress * 100
        if percent >= 10 || percent == 0 {
            return "\(Int(percent.rounded()))%"
        }
        return String(format: "%.1f%%", percent)
    }

    private func planMessage(summary: NetWorthSummary, habit: SavingsHabit, plan: MillionPlan) -> String {
        if plan.remainingMinor == 0 {
            return "You've reached 1M in \(summary.currency.rawValue)."
        }
        if habit.monthsUsed == 0 {
            return "Add a few transactions so we can measure your current saving habit."
        }
        if let months = plan.monthsNeeded, let date = plan.projectedDate {
            let pace = Money.formatted(minor: plan.monthlySavingsMinor, currency: summary.currency)
            let duration = NetWorthEngine.durationText(months: months)
            return "At \(pace) saved per month, you could reach 1M in \(duration) — around \(date.formatted(date: .abbreviated, time: .omitted))."
        }
        return "Your current habits don't grow net worth — income isn't exceeding spending. A positive monthly saving rate is needed to reach 1M."
    }

    private func habitsCard(habit: SavingsHabit) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Current habits")
                .font(.headline)
            if habit.monthsUsed == 0 {
                Text("No transaction history yet.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                habitRow("Income", habit.averageIncomeMinor, color: Theme.income)
                habitRow("Spending", habit.averageExpensesMinor, color: Theme.expense)
                habitRow(
                    "Saved per month",
                    habit.averageNetMinor,
                    color: habit.averageNetMinor >= 0 ? Theme.textPrimary : Theme.expense
                )
                Text("Averaged over the last \(habit.monthsUsed) month\(habit.monthsUsed == 1 ? "" : "s") with activity.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .themeCard()
    }

    private func habitRow(_ title: String, _ amountMinor: Int, color: Color) -> some View {
        let shown = environment.displayAmount(fromBase: amountMinor)
        return HStack {
            Text(title)
            Spacer()
            Text(Money.formatted(minor: shown.amountMinor, currency: shown.currency))
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .font(.subheadline)
    }

    private func breakdownCard(summary: NetWorthSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Theme.copy("How the bag adds up", "How the empire adds up"))
                .font(.headline)
            Text(Theme.copy("Accounts", "Stashes"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            if environment.accountBalances.isEmpty {
                Text("No accounts yet.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(environment.accountBalances) { balance in
                    let shown = environment.displayAmount(
                        minor: balance.balanceMinor,
                        currency: balance.account.currency
                    )
                    HStack {
                        Image(systemName: balance.account.type.systemImage)
                            .foregroundStyle(.secondary)
                            .frame(width: 20)
                        Text(balance.account.name)
                        Spacer()
                        Text(Money.formatted(minor: shown.amountMinor, currency: shown.currency))
                            .monospacedDigit()
                            .foregroundStyle(shown.amountMinor < 0 ? Theme.expense : Theme.textPrimary)
                    }
                    .font(.subheadline)
                }
            }
            Divider()
            HStack {
                Text("Owed to you")
                Spacer()
                Text(Money.formatted(minor: summary.receivablesMinor, currency: summary.currency))
                    .monospacedDigit()
                    .foregroundStyle(summary.receivablesMinor > 0 ? Theme.primary : .secondary)
            }
            .font(.subheadline)
            if environment.receivables.isEmpty {
                Text("No money owed to you tracked.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Divider()
            HStack {
                Text(Theme.copy("Damage Control", "Damage Report"))
                Spacer()
                Text(Money.formatted(minor: summary.liabilitiesMinor, currency: summary.currency))
                    .monospacedDigit()
                    .foregroundStyle(summary.liabilitiesMinor > 0 ? Theme.expense : .secondary)
            }
            .font(.subheadline)
            if environment.loans.isEmpty {
                Text("No damage recorded")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .themeCard()
    }

    private func connectedCard() -> some View {
        let bills = upcomingBills()
        let goals = goalsSummary()
        return VStack(alignment: .leading, spacing: 10) {
            Text(Theme.copy("Connected to your plan", "Wired into the plan"))
                .font(.headline)
            HStack {
                Label("Bills · next 30 days", systemImage: "calendar.badge.clock")
                Spacer()
                Text(
                    bills.count == 0
                        ? "None"
                        : "\(bills.count) · \(Money.formatted(minor: bills.totalMinor, currency: bills.currency))"
                )
                .foregroundStyle(.secondary)
            }
            HStack {
                Label("Savings goals", systemImage: "target")
                Spacer()
                Text(
                    goals.active == 0
                        ? "None"
                        : "\(goals.active) active · \(goals.percent)% funded"
                )
                .foregroundStyle(.secondary)
            }
            if environment.attentionBills.isEmpty {
                Text("No bills need attention right now.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            } else {
                Text("\(environment.attentionBills.count) bill reminder\(environment.attentionBills.count == 1 ? "" : "s") waiting in Bills.")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }
        }
        .font(.subheadline)
        .padding()
        .themeCard()
    }

    private func upcomingBills() -> (count: Int, totalMinor: Int, currency: CurrencyCode) {
        let target = environment.effectiveDisplayCurrency
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let horizon = calendar.date(byAdding: .day, value: 30, to: today) ?? today
        var count = 0
        var total = 0
        for bill in environment.bills {
            guard environment.billStatus(for: bill) != .paid else { continue }
            let due = environment.billDueDate(for: bill)
            guard due >= today, due <= horizon else { continue }
            count += 1
            let shown = environment.displayAmount(
                minor: bill.amountMinor,
                currency: environment.billCurrency(for: bill)
            )
            if shown.currency == target {
                total += shown.amountMinor
            }
        }
        return (count, total, target)
    }

    private func goalsSummary() -> (active: Int, percent: Int) {
        let activeGoals = environment.goals.filter {
            environment.effectiveGoalStatus(for: $0) != .completed
        }
        guard !activeGoals.isEmpty else { return (0, 0) }
        let target = environment.effectiveDisplayCurrency
        var contributed = 0
        var targetSum = 0
        for goal in activeGoals {
            let contributedShown = environment.displayAmount(
                fromBase: environment.contributedMinor(for: goal)
            )
            let targetShown = environment.displayAmount(fromBase: goal.targetMinor)
            if contributedShown.currency == target { contributed += contributedShown.amountMinor }
            if targetShown.currency == target { targetSum += targetShown.amountMinor }
        }
        let percent = targetSum > 0
            ? min(100, Int((Double(contributed) / Double(targetSum)) * 100))
            : 0
        return (activeGoals.count, percent)
    }
}
