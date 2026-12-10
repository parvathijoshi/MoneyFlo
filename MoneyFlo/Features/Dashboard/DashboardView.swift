import SwiftUI

struct DashboardView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var showQuickEntry = false
    @State private var showTransfer = false
    @State private var showBills = false
    @State private var showGoals = false
    @State private var showChat = false

    var body: some View {
        @Bindable var environment = environment
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    heroSection
                    ProfileSwitch(scope: $environment.profileScope)
                    if let syncError = environment.lastSyncError {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "exclamationmark.icloud.fill")
                                .foregroundStyle(Theme.warning)
                            Text(syncError)
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                            Spacer()
                            Button {
                                environment.dismissSyncError()
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Theme.textTertiary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(12)
                        .background(Theme.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                    }
                    if let alert = environment.activeBudgetAlert {
                        BudgetAlertBanner(alert: alert) {
                            environment.dismissBudgetAlert()
                        }
                    }
                    billReminderBanner
                    summaryCards
                    quickEntryButton
                    majorGoalsSection
                    accountsSection
                    recentTransactionsSection
                }
                .padding()
            }
            .themedScreen()
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    chatToolbarButton
                }
                ToolbarItem(placement: .topBarTrailing) {
                    SyncStatusView(state: environment.syncState)
                }
            }
            .sheet(isPresented: $showQuickEntry) {
                QuickEntryView()
            }
            .sheet(isPresented: $showTransfer) {
                TransferView()
            }
            .sheet(isPresented: $showBills) {
                NavigationStack {
                    BillsView()
                }
            }
            .sheet(isPresented: $showGoals) {
                GoalsView()
            }
            .sheet(isPresented: $showChat) {
                MoneyChatView()
            }
        }
    }

    private var chatToolbarButton: some View {
        Button {
            showChat = true
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "bubble.left.and.bubble.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.primary)
                    .frame(width: 34, height: 34)
                    .background(Theme.primaryPale, in: Circle())

                if environment.hasPendingChatConfirmation {
                    Circle()
                        .fill(Theme.expense)
                        .frame(width: 8, height: 8)
                        .offset(x: 1, y: -1)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Theme.copy("Money Chat", "The Wire"))
        .accessibilityIdentifier("moneyChatButton")
    }

    @ViewBuilder
    private var billReminderBanner: some View {
        let attention = environment.attentionBills
        if let first = attention.first {
            Button {
                showBills = true
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "bell.badge.fill")
                        .foregroundStyle(Theme.primary)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(attention.count == 1 ? "1 bill reminder" : "\(attention.count) bill reminders")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Text(billReminderDetail(first, extra: attention.count - 1))
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                }
                .padding()
                .background(Theme.primaryPale, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Theme.cardBorder, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
    }

    private func billReminderDetail(_ bill: Bill, extra: Int) -> String {
        let status = environment.billStatus(for: bill)
        let due = environment.billDueDate(for: bill)
        let phrase: String
        if status == .overdue {
            phrase = "\(bill.name) was due \(due.formatted(date: .abbreviated, time: .omitted))"
        } else {
            phrase = "\(bill.name) is due \(due.formatted(date: .abbreviated, time: .omitted))"
        }
        return extra > 0 ? "\(phrase) · plus \(extra) more" : phrase
    }

    private var heroSection: some View {
        let owners = environment.scopeOwnerIDs
        let ownerSet = Set(owners)
        let month = Date().formatted(.dateTime.month(.wide).year()).uppercased()
        let accountCount = environment.accounts.filter { ownerSet.contains($0.ownerId) }.count
        let monthKey = Money.monthKey(for: Date())
        let transactionCount = environment.transactions.filter {
            ownerSet.contains($0.ownerId) && Money.monthKey(for: $0.date) == monthKey
        }.count
        let name = environment.currentMember?.displayName ?? "you"

        return VStack(alignment: .leading, spacing: 8) {
            HeroCard(
                eyebrow: "MONEYFLO · \(month)",
                greeting: Theme.copy(
                    "Hey bestie, \(name)",
                    "What's good, \(name)"
                ),
                subtitle: "Household currency: \(environment.baseCurrency.rawValue)",
                meta: [
                    "\(accountCount) account\(accountCount == 1 ? "" : "s")",
                    "\(transactionCount) transaction\(transactionCount == 1 ? "" : "s") this month"
                ],
                initials: String(name.prefix(1)).uppercased()
            )

            if environment.isDemoMode {
                Text(
                    Theme.copy(
                        "Demo preview — everything here is imaginary",
                        "Demo run — none of this is real"
                    )
                )
                .font(.caption2)
                .foregroundStyle(Theme.textSecondary)
            }
        }
    }

    private var summaryCards: some View {
        let owners = environment.scopeOwnerIDs
        let income = environment.currentMonthIncomeMinor(ownerIDs: owners)
        let expenses = environment.currentMonthExpenseMinor(ownerIDs: owners)
        return HStack(spacing: 12) {
            summaryCard(title: Theme.copy("Cash in", "Stacked"), amountMinor: income, color: Theme.income)
            summaryCard(title: Theme.copy("Spent", "Burned"), amountMinor: expenses, color: Theme.expense)
        }
    }

    private func summaryCard(title: String, amountMinor: Int, color: Color) -> some View {
        let shown = environment.displayAmount(fromBase: amountMinor)
        return VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .tracking(1.1)
                .foregroundStyle(Theme.textSecondary)
            Text(Money.formatted(minor: shown.amountMinor, currency: shown.currency))
                .monospacedDigit()
                .font(.headline.weight(.semibold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .themeCard(cornerRadius: 20)
    }

    private var quickEntryButton: some View {
        HStack(spacing: 12) {
            Button {
                showQuickEntry = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 28, height: 28)
                        .background(
                            (Theme.isDark ? Color.black : Color.white).opacity(0.16),
                            in: Circle()
                        )
                    Text(Theme.copy("Money move", "Make a move"))
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Theme.isDark ? Color.black : Color.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
                .background(
                    LinearGradient(
                        colors: [Theme.primary, Theme.primaryDeep],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                )
                .shadow(color: Theme.primary.opacity(0.25), radius: 10, x: 0, y: 5)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("quickEntryButton")
            .accessibilityHint("Opens the quick transaction entry screen")

            Button {
                showTransfer = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.subheadline.weight(.bold))
                    Text(Theme.copy("Shuffle", "Move money"))
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Theme.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
                .background(
                    Theme.card,
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Theme.cardBorder, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("transferButton")
            .accessibilityHint("Opens the account transfer screen")
        }
    }

    private var dashboardGoals: [SavingsGoal] {
        let owners = Set(environment.scopeOwnerIDs)
        return Array(
            environment.goals
                .filter {
                    owners.contains($0.ownerId)
                        && environment.effectiveGoalStatus(for: $0) != .completed
                }
                .sorted { environment.goalProgress(for: $0) > environment.goalProgress(for: $1) }
                .prefix(4)
        )
    }

    private var goalCardTints: [Color] {
        if Theme.isNeon {
            return [Theme.cardAlt, Theme.primaryPale, Color(hex: 0x1E1A24), Color(hex: 0x161C1C)]
        }
        return [Theme.accentPink, Theme.accentPurple, Theme.accentYellow, Theme.accentMint]
    }

    private var majorGoalsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(Theme.copy("Big dream funds", "Stack Season"))
                    .font(.headline)
                Spacer()
                Button("See all") {
                    showGoals = true
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.primary)
            }

            if dashboardGoals.isEmpty {
                Button {
                    showGoals = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "target")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.primary)
                            .frame(width: 34, height: 34)
                            .background(Theme.card.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Theme.copy("Start a dream fund", "Start a stack"))
                                .font(.subheadline.weight(.semibold))
                            Text(Theme.copy("Future you says thank you", "Future you will respect the move."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(Theme.primary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(
                        Theme.primaryPale,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(Array(dashboardGoals.enumerated()), id: \.element.id) { index, goal in
                            goalCard(goal, tint: goalCardTints[index % goalCardTints.count])
                        }
                    }
                }
            }
        }
    }

    private func goalCard(_ goal: SavingsGoal, tint: Color) -> some View {
        let contributed = environment.contributedMinor(for: goal)
        let progress = environment.goalProgress(for: goal)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(GoalEmoji.emoji(for: goal))
                    .font(.system(size: 17))
                    .frame(width: 30, height: 30)
                    .background(
                        Theme.card.opacity(Theme.isNeon ? 0.08 : 0.55),
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                    )
                Text(goal.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            }
            Text(environment.formattedFromBase(minor: contributed))
                .font(.title3.bold())
                .foregroundStyle(Theme.isNeon ? Theme.primary : Theme.primaryDeep)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("of \(environment.formattedFromBase(minor: goal.targetMinor))")
                .font(.caption2)
                .foregroundStyle(.secondary)
            CuteProgressBar(progress: progress, tint: Theme.primary, height: 7)
        }
        .padding(14)
        .frame(width: 205, alignment: .leading)
        .background(tint, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var accountsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Theme.copy("Money pots", "Stashes"))
                .font(.headline)
            if environment.accountBalances.isEmpty {
                Text(Theme.copy("No money pots yet — create one from More → Money Pots", "No stashes yet — create one from More → Stashes"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            }
            ForEach(environment.accountBalances) { balance in
                let shown = environment.displayAmount(
                    minor: balance.balanceMinor,
                    currency: balance.account.currency
                )
                HStack {
                    Image(systemName: balance.account.type.systemImage)
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading) {
                        Text(balance.account.name)
                        Text(balance.account.currency.displayName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(Money.formatted(minor: shown.amountMinor, currency: shown.currency))
                            .monospacedDigit()
                        if shown.converted {
                            Text(Money.formatted(minor: balance.balanceMinor, currency: balance.account.currency))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .themeCard(cornerRadius: 20)
    }

    private var recentTransactionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Theme.copy("Latest money moves", "Recent moves"))
                .font(.headline)
            if environment.scopedTransactions.isEmpty {
                Text("No transactions yet. Add your first one above.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            } else {
                ForEach(environment.scopedTransactions.prefix(5)) { transaction in
                    TransactionRow(
                        transaction: transaction,
                        accountName: environment.account(for: transaction.accountId)?.name ?? "Account",
                        categoryName: environment.categoryDisplayName(for: transaction.categoryId),
                        currency: environment.account(for: transaction.accountId)?.currency ?? environment.baseCurrency
                    )
                }
            }
        }
    }
}

struct TransactionRow: View {
    let transaction: Transaction
    let accountName: String
    let categoryName: String
    let currency: CurrencyCode

    @Environment(AppEnvironment.self) private var environment

    private var shownAmount: DisplayAmount {
        let signedBase = transaction.type == .income
            ? transaction.baseAmountMinor
            : -transaction.baseAmountMinor
        return environment.displayAmount(minor: signedBase, currency: transaction.baseCurrency)
    }

    private var categoryEmoji: String {
        environment.category(for: transaction.categoryId).map(CategoryEmoji.emoji(for:)) ?? "🏷️"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            CategoryIconTile(emoji: categoryEmoji, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.description)
                    .font(.subheadline.weight(.medium))
                Text("\(categoryName) · \(accountName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(transaction.date, style: .date)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                CurrencyText(
                    amountMinor: shownAmount.amountMinor,
                    currency: shownAmount.currency,
                    showSign: true
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(transaction.type == .income ? Theme.income : Theme.textPrimary)
                if currency != shownAmount.currency {
                    Text(Money.formatted(minor: transaction.amountMinor, currency: currency))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
