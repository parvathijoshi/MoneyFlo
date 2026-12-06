import SwiftUI

struct SummariesView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedMonth = Money.monthKey(for: Date())

    private var isCurrentMonth: Bool {
        selectedMonth == environment.currentMonthKey
    }

    var body: some View {
        @Bindable var environment = environment
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ProfileSwitch(scope: $environment.profileScope)

                    monthHeader

                    let income = environment.monthIncomeMinor(
                        ownerIDs: environment.scopeOwnerIDs,
                        month: selectedMonth
                    )
                    let expenses = environment.monthExpenseMinor(
                        ownerIDs: environment.scopeOwnerIDs,
                        month: selectedMonth
                    )
                    let net = income - expenses

                    HStack(spacing: 12) {
                        summaryTile(Theme.copy("Cash in", "Stacked"), income, Theme.income)
                        summaryTile(Theme.copy("Spent", "Burned"), expenses, Theme.expense)
                        summaryTile(Theme.copy("Leftover", "Left to stack"), net, Theme.primary)
                    }

                    categoryBreakdown
                }
                .padding()
            }
            .themedScreen()
            .navigationTitle(Theme.copy("Money Tea", "The Playbook"))
        }
        .onAppear {
            selectedMonth = environment.currentMonthKey
        }
        .onChange(of: scenePhase) { _, newPhase in
            // The summary always stays on the live month when you come back.
            if newPhase == .active {
                selectedMonth = environment.currentMonthKey
            }
        }
    }

    private var monthHeader: some View {
        let monthStart = Money.monthStart(from: selectedMonth) ?? Date()
        return HStack(spacing: 12) {
            Button {
                shiftMonth(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.bold))
                    .frame(width: 34, height: 34)
                    .background(Theme.primaryPale, in: Circle())
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(monthStart, format: .dateTime.month(.wide).year())
                    .font(.headline)
                Text(
                    environment.profileScope.displayName
                        + " view · " + environment.effectiveDisplayCurrency.rawValue
                        + (isCurrentMonth
                            ? Theme.copy(" · live", " · live")
                            : Theme.copy(" · throwback", " · archive"))
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                shiftMonth(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.bold))
                    .frame(width: 34, height: 34)
                    .background(
                        isCurrentMonth ? Theme.cardAlt : Theme.primaryPale,
                        in: Circle()
                    )
                    .foregroundStyle(isCurrentMonth ? Theme.textTertiary : Theme.primary)
            }
            .buttonStyle(.plain)
            .disabled(isCurrentMonth)
        }
    }

    private func shiftMonth(_ delta: Int) {
        guard let start = Money.monthStart(from: selectedMonth),
              let shifted = Calendar.current.date(byAdding: .month, value: delta, to: start) else {
            return
        }
        selectedMonth = min(Money.monthKey(for: shifted), environment.currentMonthKey)
    }

    private func summaryTile(_ title: String, _ amount: Int, _ color: Color) -> some View {
        let shown = environment.displayAmount(fromBase: amount)
        return VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(Money.formatted(minor: shown.amountMinor, currency: shown.currency))
                .monospacedDigit()
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
                .minimumScaleFactor(0.55)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .themeCard(cornerRadius: 20)
    }

    private var categoryBreakdown: some View {
        let rows = environment.categoryMonthSummary(
            ownerIDs: environment.scopeOwnerIDs,
            month: selectedMonth
        )
        let overCount = rows.filter(\.isOverLimit).count
        let maximumSpent = rows.map(\.spentMinor).max() ?? 0
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(Theme.copy("Category tea", "Category breakdown"))
                    .font(.headline)
                Spacer()
                if overCount > 0 {
                    Text(Theme.copy("\(overCount) over limit", "\(overCount) over the line"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.expense)
                } else if !rows.isEmpty {
                    Text(Theme.copy("all within limits", "All within limits"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if rows.isEmpty {
                Text(Theme.copy("No spending yet — proud of you", "No spending yet. Clean slate."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    categoryRow(row, index: index, maximumSpent: maximumSpent)
                }
            }
        }
        .padding()
        .themeCard(cornerRadius: 20)
    }

    private func categoryRow(
        _ row: CategoryMonthSummary,
        index: Int,
        maximumSpent: Int
    ) -> some View {
        let spent = environment.displayAmount(fromBase: row.spentMinor)
        let limit = row.limitMinor.map { environment.displayAmount(fromBase: $0) }
        let tint = row.isOverLimit
            ? Theme.expense
            : (row.limitMinor == nil
                ? Theme.primary.opacity(0.45)
                : Theme.chartPalette[index % Theme.chartPalette.count])
        let progress: Double = row.limitMinor != nil
            ? row.progress
            : (maximumSpent > 0 ? Double(row.spentMinor) / Double(maximumSpent) : 0)

        return VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center, spacing: 8) {
                CategoryIconTile(emoji: row.emoji, size: 28)
                Text(row.name)
                    .font(.subheadline)
                if row.isOverLimit {
                    Text(Theme.copy("OVER", "OVER"))
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Theme.expense.opacity(0.14), in: Capsule())
                        .foregroundStyle(Theme.expense)
                }
                Spacer()
                if let limit {
                    Text(
                        "\(Money.formatted(minor: spent.amountMinor, currency: spent.currency)) of "
                            + "\(Money.formatted(minor: limit.amountMinor, currency: limit.currency))"
                    )
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                } else {
                    Text(Money.formatted(minor: spent.amountMinor, currency: spent.currency))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            CuteProgressBar(progress: progress, tint: tint, height: 8)

            if let limitMinor = row.limitMinor, let limit {
                if row.isOverLimit {
                    let over = environment.displayAmount(fromBase: row.spentMinor - limitMinor)
                    Text(
                        Theme.copy(
                            "Over by \(Money.formatted(minor: over.amountMinor, currency: over.currency))",
                            "Over by \(Money.formatted(minor: over.amountMinor, currency: over.currency))"
                        )
                    )
                        .font(.caption2)
                        .foregroundStyle(Theme.expense)
                } else {
                    let left = environment.displayAmount(fromBase: max(0, limitMinor - row.spentMinor))
                    Text(
                        Theme.copy(
                            "\(Money.formatted(minor: left.amountMinor, currency: left.currency)) left",
                            "\(Money.formatted(minor: left.amountMinor, currency: left.currency)) left"
                        )
                    )
                        .font(.caption2)
                        .foregroundStyle(Theme.income)
                }
            } else {
                Text(Theme.copy("No limit yet — add one in Coin Control", "No limit yet — add one in Budget Control."))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
