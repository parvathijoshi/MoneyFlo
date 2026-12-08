import Foundation
import Observation
import WidgetKit

enum SyncState: Equatable {
    case localOnly
    case synced
    case pending
    case offline

    var label: String {
        switch self {
        case .localOnly: return "Local preview"
        case .synced: return "Synced"
        case .pending: return "Syncing..."
        case .offline: return "Offline"
        }
    }

    var systemImage: String {
        switch self {
        case .localOnly: return "iphone"
        case .synced: return "checkmark.icloud"
        case .pending: return "arrow.triangle.2.circlepath.icloud"
        case .offline: return "icloud.slash"
        }
    }
}

struct BudgetAlert: Identifiable, Equatable {
    var id: String
    var title: String
    var message: String
}

struct CategoryExpenseRow: Identifiable, Equatable {
    var id: String
    var name: String
    var amountMinor: Int
}

/// An amount prepared for display in the signed-in member's currency.
struct DisplayAmount: Equatable {
    var amountMinor: Int
    var currency: CurrencyCode
    /// True when the amount was converted from another currency.
    var converted: Bool
}

struct NetWorthSummary: Equatable {
    var assetsMinor: Int
    var liabilitiesMinor: Int
    var netWorthMinor: Int
    /// Outstanding money owed back to the household, included in assets.
    var receivablesMinor: Int
    var currency: CurrencyCode
    /// Currencies whose balances could not be included because no exchange
    /// rate was available yet.
    var skippedCurrencies: [CurrencyCode]
}

/// Average monthly income, spending, and net saving derived from recent
/// transactions, in the household base currency.
struct SavingsHabit: Equatable {
    var averageIncomeMinor: Int
    var averageExpensesMinor: Int
    var averageNetMinor: Int
    var monthsUsed: Int
}

enum LedgerError: LocalizedError, Equatable {
    case amountMustBePositive
    case descriptionRequired
    case accountMissing
    case categoryMissing
    case categoryTypeMismatch
    case transferAccountsMustDiffer
    case transferAccountMissing
    case paymentExceedsBalance
    case paymentDateInFuture
    case budgetLimitMustBePositive
    case targetDateMustBeFuture
    case accountNameRequired
    case duplicateAccountName
    case accountInUse
    case categoryNameRequired
    case duplicateCategoryName
    case categoryInUse
    case billNotFound
    case billNameRequired
    case receivableNameRequired
    case receivableInUse
    case loanNameRequired
    case notOwner

    var errorDescription: String? {
        switch self {
        case .amountMustBePositive: return "Enter an amount greater than zero."
        case .descriptionRequired: return "Add a short description."
        case .accountMissing: return "Choose an account."
        case .categoryMissing: return "Choose a category."
        case .categoryTypeMismatch: return "The category does not match the transaction type."
        case .transferAccountsMustDiffer: return "Choose two different accounts for a transfer."
        case .transferAccountMissing: return "Choose both the source and destination accounts."
        case .paymentExceedsBalance: return "The payment cannot be greater than the outstanding balance."
        case .paymentDateInFuture: return "Loan payments cannot be dated in the future."
        case .budgetLimitMustBePositive: return "Enter a budget greater than zero."
        case .targetDateMustBeFuture: return "Choose a target date at least one month in the future."
        case .accountNameRequired: return "Enter an account name."
        case .duplicateAccountName: return "An account with this name already exists."
        case .accountInUse: return "This account has transactions or transfers and cannot be deleted."
        case .categoryNameRequired: return "Enter a category name."
        case .duplicateCategoryName: return "A category with this name already exists."
        case .categoryInUse: return "This category is used by transactions or budgets and cannot be deleted."
        case .billNotFound: return "This bill could not be found."
        case .billNameRequired: return "Enter a bill name."
        case .receivableNameRequired: return "Enter who owes you or what the money was for."
        case .receivableInUse: return "This receivable already has money received. Settle it instead of deleting."
        case .loanNameRequired: return "Enter a loan name."
        case .notOwner: return "Only the creator can change this item."
        }
    }
}

@MainActor
@Observable
final class AppEnvironment {
    var household: Household
    var members: [MemberProfile]
    var accounts: [Account]
    var categories: [Category]
    var transactions: [Transaction]
    var transfers: [Transfer]
    var budgets: [MonthlyBudget]
    var goals: [SavingsGoal]
    var contributions: [GoalContribution]
    var loans: [Loan]
    var loanPayments: [LoanPayment]
    var bills: [Bill]
    var billPayments: [BillPayment]
    var receivables: [Receivable]
    var receivablePayments: [ReceivablePayment]
    var accountAdjustments: [AccountAdjustment]
    var chatMessages: [ChatMessage] = []
    var olderChatMessages: [ChatMessage] = []

    var currentMemberID: String
    var profileScope: ProfileScope = .me
    var syncState: SyncState = .localOnly
    var themeID: ThemeID = .blush
    var isFirebaseConfigured: Bool
    var lastErrorMessage: String?
    var lastSyncError: String?
    var activeBudgetAlert: BudgetAlert?

    /// Conversion rates into the current member's display currency, keyed by source currency.
    /// The display currency itself maps to 1. Missing entries mean no rate is available.
    private(set) var ratesToDisplay: [CurrencyCode: Decimal] = [:]

    @ObservationIgnored private var ratesTarget: CurrencyCode?
    @ObservationIgnored private var ratesRefreshTask: Task<Void, Never>?

    @ObservationIgnored private let notificationService = NotificationService()

    @ObservationIgnored private let rateService: ExchangeRateProviding

    init(
        household: Household,
        members: [MemberProfile],
        accounts: [Account],
        categories: [Category],
        transactions: [Transaction],
        transfers: [Transfer],
        budgets: [MonthlyBudget],
        goals: [SavingsGoal],
        contributions: [GoalContribution],
        loans: [Loan],
        loanPayments: [LoanPayment],
        bills: [Bill] = [],
        billPayments: [BillPayment] = [],
        receivables: [Receivable] = [],
        receivablePayments: [ReceivablePayment] = [],
        accountAdjustments: [AccountAdjustment] = [],
        currentMemberID: String,
        isFirebaseConfigured: Bool,
        rateService: ExchangeRateProviding = ExchangeRateService()
    ) {
        self.household = household
        self.members = members
        self.accounts = accounts
        self.categories = categories
        self.transactions = transactions
        self.transfers = transfers
        self.budgets = budgets
        self.goals = goals
        self.contributions = contributions
        self.loans = loans
        self.loanPayments = loanPayments
        self.bills = bills
        self.billPayments = billPayments
        self.receivables = receivables
        self.receivablePayments = receivablePayments
        self.accountAdjustments = accountAdjustments
        self.currentMemberID = currentMemberID
        self.isFirebaseConfigured = isFirebaseConfigured
        self.rateService = rateService
        let sharedTheme = AppThemeStore.loadSharedTheme()
        let forcedTheme = ProcessInfo.processInfo.environment["MONEYFLO_THEME"]
            .flatMap(ThemeID.init(rawValue:))
        let launchTheme = forcedTheme ?? sharedTheme
        self.themeID = launchTheme
        Theme.apply(launchTheme)
    }

    @ObservationIgnored var session: LedgerSession?

    var isDemoMode: Bool { session == nil }

    var currentMember: MemberProfile? {
        members.first { $0.id == currentMemberID }
    }

    func resetForSignedOut() {
        household = Household(
            id: "",
            memberUids: [],
            baseCurrency: .CAD,
            createdBy: "",
            createdAt: Date(),
            invite: nil,
            activityStartedAt: nil
        )
        members = []
        accounts = []
        categories = []
        transactions = []
        transfers = []
        budgets = []
        goals = []
        contributions = []
        loans = []
        loanPayments = []
        bills = []
        billPayments = []
        receivables = []
        receivablePayments = []
        accountAdjustments = []
        chatMessages = []
        olderChatMessages = []
        currentMemberID = ""
        profileScope = .me
        syncState = .localOnly
        lastSyncError = nil
        setThemeLocally(.blush)
    }

    // MARK: - Theme

    /// Resolves the theme for the signed-in member: explicit device override,
    /// then the synced profile preference, then Blush.
    func applyThemePreference() {
        guard !currentMemberID.isEmpty else {
            setThemeLocally(.blush)
            return
        }

        if let local = AppThemeStore.loadLocalOverride(uid: currentMemberID) {
            setThemeLocally(local)
            return
        }

        if let raw = currentMember?.themeID,
           let profileTheme = ThemeID(rawValue: raw) {
            AppThemeStore.saveLocalOverride(profileTheme, uid: currentMemberID)
            setThemeLocally(profileTheme)
        } else {
            setThemeLocally(.blush)
        }
    }

    func setTheme(_ id: ThemeID) {
        setThemeLocally(id)
        guard !currentMemberID.isEmpty else { return }
        AppThemeStore.saveLocalOverride(id, uid: currentMemberID)

        guard let index = members.firstIndex(where: { $0.id == currentMemberID }) else { return }
        members[index].themeID = id.rawValue
        let updated = members[index]
        if let session {
            Task { try? await session.saveMember(updated) }
        }
    }

    private func setThemeLocally(_ id: ThemeID) {
        themeID = id
        Theme.apply(id)
        WidgetCenter.shared.reloadTimelines(ofKind: "MoneyFloSummaryWidget")
    }

    // MARK: - Sync health

    func updateSyncState(hasPendingWrites: Bool, isFromCache: Bool) {
        if hasPendingWrites {
            syncState = .pending
        } else if isFromCache {
            syncState = .offline
        } else {
            syncState = .synced
            lastSyncError = nil
        }
    }

    func reportSyncFailure(_ error: Error) {
        let message = error.localizedDescription
        let lower = message.lowercased()
        if lower.contains("resource exhausted") || lower.contains("quota") || lower.contains("429") {
            lastSyncError = "MoneyFlo hit the free sync limit. Your changes are saved on this phone and will sync when the limit resets."
        } else if lower.contains("permission") || lower.contains("insufficient") {
            lastSyncError = "Sync is blocked by a permissions issue. Your changes are saved locally."
        } else {
            lastSyncError = "Sync issue: \(message)"
        }
        syncState = .offline
    }

    func dismissSyncError() {
        lastSyncError = nil
    }

    var partner: MemberProfile? {
        members.first { $0.id != currentMemberID }
    }

    var baseCurrency: CurrencyCode {
        household.baseCurrency
    }

    /// The currency this member prefers for viewing household amounts.
    var displayCurrency: CurrencyCode {
        currentMember?.displayCurrency ?? baseCurrency
    }

    /// The currency amounts are actually rendered in right now. Falls back to the
    /// household base currency until the exchange rate for the member's preferred
    /// display currency has been loaded.
    var effectiveDisplayCurrency: CurrencyCode {
        if displayCurrency == baseCurrency { return baseCurrency }
        return ratesToDisplay[baseCurrency] != nil ? displayCurrency : baseCurrency
    }

    /// Converts an amount from the given currency into the member's display
    /// currency. Falls back to the source currency when no rate is available.
    func displayAmount(minor: Int, currency: CurrencyCode) -> DisplayAmount {
        let target = displayCurrency
        if currency == target {
            return DisplayAmount(amountMinor: minor, currency: target, converted: false)
        }
        if let rate = ratesToDisplay[currency] {
            return DisplayAmount(
                amountMinor: Money.convertedMinorUnits(amountMinor: minor, rate: rate),
                currency: target,
                converted: true
            )
        }
        return DisplayAmount(amountMinor: minor, currency: currency, converted: false)
    }

    /// Converts an amount stored in the household base currency for display.
    func displayAmount(fromBase minor: Int) -> DisplayAmount {
        displayAmount(minor: minor, currency: baseCurrency)
    }

    /// Convenience for inline text like "Spent \(environment.formattedFromBase(...))".
    func formattedFromBase(minor: Int) -> String {
        let shown = displayAmount(fromBase: minor)
        return Money.formatted(minor: shown.amountMinor, currency: shown.currency)
    }

    // MARK: - Widget snapshot

    /// The live, household-wide summary for the current month, rendered in the
    /// member's display currency.
    func monthlySummarySnapshot() -> MonthlySummarySnapshot {
        let month = currentMonthKey
        let ownerIDs = members.map(\.id)
        let income = displayAmount(
            fromBase: monthIncomeMinor(ownerIDs: ownerIDs, month: month)
        )
        let expenses = displayAmount(
            fromBase: monthExpenseMinor(ownerIDs: ownerIDs, month: month)
        )
        let label = Money.monthStart(from: month)?
            .formatted(Date.FormatStyle().month(.wide).year()) ?? month
        let overBudgetCount = CategorySummaryEngine.rows(
            transactions: transactions,
            budgets: budgets,
            categories: categories,
            ownerIDs: ownerIDs,
            month: month
        )
        .filter(\.isOverLimit)
        .count
        return MonthlySummarySnapshot(
            monthKey: month,
            monthLabel: label,
            scopeLabel: "Household",
            incomeMinor: income.amountMinor,
            expensesMinor: expenses.amountMinor,
            netMinor: income.amountMinor - expenses.amountMinor,
            currencyCode: income.currency.rawValue,
            overBudgetCount: overBudgetCount,
            updatedAt: Date()
        )
    }

    /// Writes the snapshot for the Home Screen widget and refreshes it.
    func publishMonthlySummarySnapshot() {
        monthlySummarySnapshot().save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Loads the exchange rates needed to show every household amount in the
    /// current member's display currency. Rates that were already loaded are
    /// kept while a refresh is running.
    func refreshDisplayRates() {
        ratesRefreshTask?.cancel()
        let target = displayCurrency
        if ratesTarget != target {
            ratesTarget = target
            ratesToDisplay = [target: 1]
        }
        let sources = Set([baseCurrency] + accounts.map(\.currency)).subtracting([target])
        let overrides = manualRateOverrides
        ratesRefreshTask = Task { [weak self] in
            guard let self else { return }
            for source in sources {
                if Task.isCancelled { return }
                guard let quote = try? await self.rateService.quote(
                    from: source,
                    to: target,
                    manualOverrides: overrides
                ) else { continue }
                if Task.isCancelled { return }
                self.ratesToDisplay[source] = quote.rate
                self.publishMonthlySummarySnapshot()
            }
            if Task.isCancelled { return }
            self.publishMonthlySummarySnapshot()
        }
    }

    /// Updates the signed-in member's personal display currency and persists it
    /// to their profile document.
    func updateDisplayCurrency(_ currency: CurrencyCode) {
        guard let index = members.firstIndex(where: { $0.id == currentMemberID }) else { return }
        guard members[index].displayCurrency != currency else { return }
        let previous = members[index].displayCurrency
        members[index].displayCurrency = currency
        refreshDisplayRates()
        publishMonthlySummarySnapshot()

        guard let session else { return }
        let updated = members[index]
        Task {
            do {
                try await session.saveMember(updated)
            } catch {
                if let current = self.members.firstIndex(where: { $0.id == updated.id }),
                   self.members[current].displayCurrency == currency {
                    self.members[current].displayCurrency = previous
                    self.refreshDisplayRates()
                }
                self.lastErrorMessage = error.localizedDescription
            }
        }
    }

    var currentMonthKey: String {
        Money.monthKey(for: Date())
    }

    var scopeOwnerIDs: [String] {
        switch profileScope {
        case .me:
            return [currentMemberID]
        case .partner:
            return partner.map { [$0.id] } ?? []
        case .household:
            return members.map(\.id)
        }
    }

    var scopedTransactions: [Transaction] {
        let owners = Set(scopeOwnerIDs)
        return transactions
            .filter { owners.contains($0.ownerId) }
            .sorted { $0.date > $1.date }
    }

    var scopedBudgets: [MonthlyBudget] {
        let owners = Set(scopeOwnerIDs)
        return budgets.filter { owners.contains($0.ownerId) }
    }

    var scopedTransfers: [Transfer] {
        let owners = Set(scopeOwnerIDs)
        return transfers
            .filter { owners.contains($0.ownerId) }
            .sorted { $0.date > $1.date }
    }

    var manualRateOverrides: [String: ManualRateOverride] {
        currentMember?.manualRateOverrides ?? [:]
    }

    func member(for id: String) -> MemberProfile? {
        members.first { $0.id == id }
    }

    func memberName(for id: String) -> String {
        member(for: id)?.displayName ?? "Unknown"
    }

    func account(for id: String) -> Account? {
        accounts.first { $0.id == id }
    }

    func category(for id: String) -> Category? {
        categories.first { $0.id == id }
    }

    /// The playful display name for a category ("Retail Therapy", etc.).
    func categoryDisplayName(for id: String) -> String {
        category(for: id).map(CategoryVibes.name(for:)) ?? "Category"
    }

    func accounts(for owners: Set<String>? = nil) -> [Account] {
        guard let owners else { return accounts }
        return accounts.filter { owners.contains($0.ownerId) }
    }

    var accountBalances: [AccountBalance] {
        BalanceEngine.balances(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers,
            adjustments: accountAdjustments
        )
    }

    func monthIncomeMinor(ownerIDs: [String], month: String) -> Int {
        let owners = Set(ownerIDs)
        return transactions
            .filter {
                $0.type == .income
                    && owners.contains($0.ownerId)
                    && Money.monthKey(for: $0.date) == month
            }
            .reduce(0) { $0 + $1.baseAmountMinor }
    }

    func monthExpenseMinor(ownerIDs: [String], month: String) -> Int {
        let owners = Set(ownerIDs)
        return transactions
            .filter {
                $0.type == .expense
                    && owners.contains($0.ownerId)
                    && Money.monthKey(for: $0.date) == month
            }
            .reduce(0) { $0 + $1.baseAmountMinor }
    }

    func currentMonthIncomeMinor(ownerIDs: [String]) -> Int {
        monthIncomeMinor(ownerIDs: ownerIDs, month: currentMonthKey)
    }

    func currentMonthExpenseMinor(ownerIDs: [String]) -> Int {
        monthExpenseMinor(ownerIDs: ownerIDs, month: currentMonthKey)
    }

    func personalBudgetProgress(ownerIDs: [String], month: String? = nil) -> [BudgetProgress] {
        let owners = Set(ownerIDs)
        let selected = budgets.filter { owners.contains($0.ownerId) }
        return BudgetEngine.personalProgress(
            budgets: selected,
            transactions: transactions,
            categories: categories,
            month: month
        )
    }

    func householdBudgetProgress(month: String? = nil) -> [HouseholdBudgetProgress] {
        BudgetEngine.householdProgress(
            budgets: budgets,
            transactions: transactions,
            categories: categories,
            month: month ?? currentMonthKey
        )
    }

    /// Category spending vs. budget limits for the selected month and scope.
    func categoryMonthSummary(ownerIDs: [String], month: String) -> [CategoryMonthSummary] {
        CategorySummaryEngine.rows(
            transactions: transactions,
            budgets: budgets,
            categories: categories,
            ownerIDs: ownerIDs,
            month: month
        )
    }

    func categoryExpenseBreakdown(ownerIDs: [String], month: String) -> [CategoryExpenseRow] {
        let owners = Set(ownerIDs)
        let totals = Dictionary(grouping: transactions.filter { transaction in
            transaction.type == .expense
                && owners.contains(transaction.ownerId)
                && Money.monthKey(for: transaction.date) == month
        }, by: \.categoryId)
        return totals.map { categoryId, items in
            let matched = category(for: categoryId)
            return CategoryExpenseRow(
                id: categoryId,
                name: matched.map(CategoryVibes.name(for:)) ?? "Unknown",
                amountMinor: items.reduce(0) { $0 + $1.baseAmountMinor }
            )
        }
        .sorted { $0.amountMinor > $1.amountMinor }
    }

    func contributedMinor(for goal: SavingsGoal) -> Int {
        contributions
            .filter { $0.goalId == goal.id }
            .reduce(0) { $0 + $1.amountMinor }
    }

    func goalProgress(for goal: SavingsGoal) -> Double {
        guard goal.targetMinor > 0 else { return 0 }
        return min(1, Double(contributedMinor(for: goal)) / Double(goal.targetMinor))
    }

    func effectiveGoalStatus(for goal: SavingsGoal) -> GoalStatus {
        if goal.status == .completed { return .completed }
        if contributedMinor(for: goal) >= goal.targetMinor { return .achieved }
        if let targetDate = goal.targetDate, targetDate < Date() { return .overdue }
        return .active
    }

    func loanPaymentTotal(for loan: Loan) -> Int {
        loanPayments
            .filter { $0.loanId == loan.id }
            .reduce(0) { $0 + $1.amountMinor }
    }

    // MARK: - Mutations

    func addAccount(
        name: String,
        type: AccountType,
        currency: CurrencyCode,
        openingBalanceMinor: Int
    ) async throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LedgerError.accountNameRequired }
        guard !accounts.contains(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            throw LedgerError.duplicateAccountName
        }
        let now = Date()
        let account = Account(
            id: UUID().uuidString,
            name: trimmed,
            type: type,
            currency: currency,
            openingBalanceMinor: openingBalanceMinor,
            ownerId: currentMemberID,
            createdAt: now,
            updatedAt: now
        )
        accounts.append(account)
        do {
            try await session?.saveAccount(account)
        } catch {
            accounts.removeAll { $0.id == account.id }
            throw error
        }
        refreshDisplayRates()
        if household.activityStartedAt == nil { household.activityStartedAt = now }
    }

    func updateAccount(
        id: String,
        name: String,
        type: AccountType,
        openingBalanceMinor: Int
    ) async throws {
        guard let index = accounts.firstIndex(where: { $0.id == id }) else { return }
        guard accounts[index].ownerId == currentMemberID else { throw LedgerError.notOwner }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LedgerError.accountNameRequired }
        guard !accounts.contains(where: { $0.id != id && $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            throw LedgerError.duplicateAccountName
        }
        let previous = accounts[index]
        accounts[index].name = trimmed
        accounts[index].type = type
        accounts[index].openingBalanceMinor = openingBalanceMinor
        accounts[index].updatedAt = Date()
        do {
            try await session?.saveAccount(accounts[index])
        } catch {
            accounts[index] = previous
            throw error
        }
    }

    /// Reconciles an account to the balance shown by the bank. The delta is
    /// stored as an adjustment so it affects the balance without appearing as
    /// income, spending, or budget activity.
    func adjustAccountBalance(id: String, to balanceMinor: Int) async throws {
        guard let index = accounts.firstIndex(where: { $0.id == id }) else { return }
        guard accounts[index].ownerId == currentMemberID else { throw LedgerError.notOwner }
        let current = accountBalances
            .first { $0.account.id == id }?
            .balanceMinor ?? accounts[index].openingBalanceMinor
        let delta = balanceMinor - current
        guard delta != 0 else { return }

        let previous = accounts[index]
        accounts[index].adjustmentMinor = (previous.adjustmentMinor ?? 0) + delta
        accounts[index].updatedAt = Date()
        do {
            try await session?.saveAccount(accounts[index])
        } catch {
            accounts[index] = previous
            throw error
        }
    }

    func deleteAccount(id: String) async throws {
        guard let account = account(for: id) else { return }
        guard account.ownerId == currentMemberID else { throw LedgerError.notOwner }
        let usedByTransactions = transactions.contains { $0.accountId == id }
        let usedByTransfers = transfers.contains { $0.sourceAccountId == id || $0.destinationAccountId == id }
        let usedByBills = bills.contains { $0.accountId == id }
        let usedByLoanPayments = loanPayments.contains { $0.accountId == id }
        let usedByReceivables = receivables.contains { $0.accountId == id }
        guard !usedByTransactions && !usedByTransfers && !usedByBills
                && !usedByLoanPayments && !usedByReceivables else {
            throw LedgerError.accountInUse
        }
        accounts.removeAll { $0.id == id }
        try await session?.deleteAccount(account)
    }

    func addCategory(name: String, type: EntryType, emoji: String?) async throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LedgerError.categoryNameRequired }
        guard !categories.contains(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            throw LedgerError.duplicateCategoryName
        }
        let category = Category(
            id: UUID().uuidString,
            name: trimmed,
            emoji: emoji?.isEmpty == true ? nil : emoji,
            type: type,
            isDefault: false,
            ownerId: currentMemberID,
            active: true
        )
        categories.append(category)
        do {
            try await session?.saveCategory(category)
        } catch {
            categories.removeAll { $0.id == category.id }
            throw error
        }
    }

    func deleteCategory(id: String) async throws {
        guard let category = category(for: id) else { return }
        guard !category.isDefault else { throw LedgerError.notOwner }
        guard category.ownerId == currentMemberID else { throw LedgerError.notOwner }
        let usedByTransactions = transactions.contains { $0.categoryId == id }
        let usedByBudgets = budgets.contains { $0.categoryId == id }
        guard !usedByTransactions && !usedByBudgets else { throw LedgerError.categoryInUse }
        categories.removeAll { $0.id == id }
        try await session?.deleteCategory(category)
    }

    @discardableResult
    func addTransaction(
        type: EntryType,
        amountMinor: Int,
        date: Date,
        accountId: String,
        categoryId: String,
        description: String,
        note: String?
    ) async throws -> Transaction {
        guard amountMinor > 0 else { throw LedgerError.amountMustBePositive }
        guard !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw LedgerError.descriptionRequired
        }
        guard let account = account(for: accountId) else { throw LedgerError.accountMissing }
        guard let category = category(for: categoryId) else { throw LedgerError.categoryMissing }
        guard category.type == type else { throw LedgerError.categoryTypeMismatch }

        let quote: ExchangeRateQuote
        if account.currency == baseCurrency {
            quote = .identity(account.currency)
        } else {
            quote = try await rateService.quote(
                from: account.currency,
                to: baseCurrency,
                manualOverrides: manualRateOverrides
            )
        }

        let now = Date()
        let transaction = Transaction(
            id: UUID().uuidString,
            type: type,
            amountMinor: amountMinor,
            date: date,
            accountId: accountId,
            categoryId: categoryId,
            description: description.trimmingCharacters(in: .whitespacesAndNewlines),
            note: note?.isEmpty == true ? nil : note,
            ownerId: currentMemberID,
            baseCurrency: baseCurrency,
            lockedRate: Money.rateString(quote.rate),
            baseAmountMinor: Money.convertedMinorUnits(amountMinor: amountMinor, rate: quote.rate),
            rateSource: quote.source,
            rateTimestamp: quote.fetchedAt,
            createdAt: now,
            updatedAt: now
        )
        transactions.append(transaction)
        do {
            try await session?.saveTransaction(transaction)
        } catch {
            transactions.removeAll { $0.id == transaction.id }
            throw error
        }
        if household.activityStartedAt == nil { household.activityStartedAt = now }
        evaluateBudgetAlerts()
        publishMonthlySummarySnapshot()
        return transaction
    }

    func updateTransaction(
        id: String,
        type: EntryType,
        amountMinor: Int,
        date: Date,
        accountId: String,
        categoryId: String,
        description: String,
        note: String?
    ) async throws {
        guard let index = transactions.firstIndex(where: { $0.id == id }) else { return }
        let original = transactions[index]
        guard original.ownerId == currentMemberID else { throw LedgerError.notOwner }
        guard amountMinor > 0 else { throw LedgerError.amountMustBePositive }
        let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LedgerError.descriptionRequired }
        guard let account = account(for: accountId) else { throw LedgerError.accountMissing }
        guard let category = category(for: categoryId) else { throw LedgerError.categoryMissing }
        guard category.type == type else { throw LedgerError.categoryTypeMismatch }

        let reopenRate = original.accountId != accountId
            || !Calendar.current.isDate(original.date, inSameDayAs: date)
        let quote: ExchangeRateQuote
        if account.currency == baseCurrency {
            quote = .identity(account.currency)
        } else if reopenRate || Money.decimalRate(original.lockedRate) == nil {
            quote = try await rateService.quote(
                from: account.currency,
                to: baseCurrency,
                manualOverrides: manualRateOverrides
            )
        } else {
            quote = ExchangeRateQuote(
                from: account.currency,
                to: baseCurrency,
                rate: Money.decimalRate(original.lockedRate) ?? 1,
                source: original.rateSource,
                effectiveDate: original.rateTimestamp,
                fetchedAt: original.rateTimestamp
            )
        }

        let updated = Transaction(
            id: original.id,
            type: type,
            amountMinor: amountMinor,
            date: date,
            accountId: accountId,
            categoryId: categoryId,
            description: trimmed,
            note: note?.isEmpty == true ? nil : note,
            ownerId: original.ownerId,
            baseCurrency: baseCurrency,
            lockedRate: Money.rateString(quote.rate),
            baseAmountMinor: Money.convertedMinorUnits(amountMinor: amountMinor, rate: quote.rate),
            rateSource: quote.source,
            rateTimestamp: quote.fetchedAt,
            createdAt: original.createdAt,
            updatedAt: Date()
        )
        transactions[index] = updated
        do {
            try await session?.saveTransaction(updated)
        } catch {
            transactions[index] = original
            throw error
        }
        evaluateBudgetAlerts()
        publishMonthlySummarySnapshot()
    }

    func deleteTransaction(id: String) async throws {
        guard let index = transactions.firstIndex(where: { $0.id == id }) else { return }
        guard let account = account(for: transactions[index].accountId),
              account.ownerId == currentMemberID else { throw LedgerError.notOwner }
        let removed = transactions.remove(at: index)
        do {
            try await session?.deleteTransaction(removed)
        } catch {
            transactions.insert(removed, at: index)
            throw error
        }
        evaluateBudgetAlerts()
        publishMonthlySummarySnapshot()
    }

    func addTransfer(
        sourceAccountId: String,
        destinationAccountId: String,
        amountMinor: Int,
        date: Date,
        note: String?
    ) async throws {
        guard amountMinor > 0 else { throw LedgerError.amountMustBePositive }
        guard sourceAccountId != destinationAccountId else { throw LedgerError.transferAccountsMustDiffer }
        guard let source = account(for: sourceAccountId),
              let destination = account(for: destinationAccountId) else {
            throw LedgerError.transferAccountMissing
        }

        let quote: ExchangeRateQuote
        if source.currency == destination.currency {
            quote = .identity(source.currency)
        } else {
            quote = try await rateService.quote(
                from: source.currency,
                to: destination.currency,
                manualOverrides: manualRateOverrides
            )
        }

        let now = Date()
        let transfer = Transfer(
            id: UUID().uuidString,
            sourceAccountId: sourceAccountId,
            destinationAccountId: destinationAccountId,
            sourceAmountMinor: amountMinor,
            sourceCurrency: source.currency,
            destinationAmountMinor: Money.convertedMinorUnits(amountMinor: amountMinor, rate: quote.rate),
            destinationCurrency: destination.currency,
            lockedRate: Money.rateString(quote.rate),
            rateSource: quote.source,
            rateTimestamp: quote.fetchedAt,
            date: date,
            note: note?.isEmpty == true ? nil : note,
            ownerId: currentMemberID,
            createdAt: now,
            updatedAt: now
        )
        transfers.append(transfer)
        do {
            try await session?.saveTransfer(transfer)
        } catch {
            transfers.removeAll { $0.id == transfer.id }
            throw error
        }
        if household.activityStartedAt == nil { household.activityStartedAt = now }
    }

    func addBudget(categoryId: String, limitMinor: Int, month: String) async throws {
        guard limitMinor > 0 else { throw LedgerError.budgetLimitMustBePositive }
        guard let category = category(for: categoryId), category.type == .expense else {
            throw LedgerError.categoryTypeMismatch
        }
        let id = MonthlyBudget.documentID(ownerId: currentMemberID, categoryId: categoryId, month: month)
        let now = Date()
        let budget: MonthlyBudget
        if let index = budgets.firstIndex(where: { $0.id == id }) {
            budgets[index].limitMinor = limitMinor
            budgets[index].updatedAt = now
            budget = budgets[index]
        } else {
            budget = MonthlyBudget(
                id: id,
                ownerId: currentMemberID,
                categoryId: categoryId,
                month: month,
                limitMinor: limitMinor,
                createdAt: now,
                updatedAt: now
            )
            budgets.append(budget)
        }
        try await session?.saveBudget(budget)
        evaluateBudgetAlerts()
    }

    func addGoal(name: String, targetMinor: Int, targetDate: Date?, emoji: String?) async throws {
        guard targetMinor > 0 else { throw LedgerError.amountMustBePositive }
        let now = Date()
        let goal = SavingsGoal(
            id: UUID().uuidString,
            name: name,
            emoji: emoji?.isEmpty == true ? nil : emoji,
            targetMinor: targetMinor,
            targetDate: targetDate,
            ownerId: currentMemberID,
            status: .active,
            createdAt: now,
            updatedAt: now
        )
        goals.append(goal)
        do {
            try await session?.saveGoal(goal)
        } catch {
            goals.removeAll { $0.id == goal.id }
            throw error
        }
    }

    func addContribution(goalId: String, amountMinor: Int, date: Date, note: String?) async throws {
        guard amountMinor > 0 else { throw LedgerError.amountMustBePositive }
        guard let goal = goals.first(where: { $0.id == goalId }), goal.ownerId == currentMemberID else {
            throw LedgerError.categoryMissing
        }
        let contribution = GoalContribution(
            id: UUID().uuidString,
            goalId: goalId,
            amountMinor: amountMinor,
            date: date,
            note: note?.isEmpty == true ? nil : note,
            ownerId: currentMemberID,
            createdAt: Date()
        )
        contributions.append(contribution)
        do {
            try await session?.saveContribution(contribution)
        } catch {
            contributions.removeAll { $0.id == contribution.id }
            throw error
        }
    }

    func addLoan(name: String, balanceMinor: Int, annualRate: Decimal?) async throws {
        guard balanceMinor > 0 else { throw LedgerError.amountMustBePositive }
        let now = Date()
        let loan = Loan(
            id: UUID().uuidString,
            name: name,
            balanceMinor: balanceMinor,
            annualRate: annualRate.map { Money.rateString($0) },
            ownerId: currentMemberID,
            status: .active,
            createdAt: now,
            updatedAt: now
        )
        loans.append(loan)
        do {
            try await session?.saveLoan(loan)
        } catch {
            loans.removeAll { $0.id == loan.id }
            throw error
        }
    }

    func updateLoan(
        id: String,
        name: String,
        balanceMinor: Int,
        annualRate: Decimal?
    ) async throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LedgerError.loanNameRequired }
        guard balanceMinor >= 0 else { throw LedgerError.amountMustBePositive }
        guard let index = loans.firstIndex(where: { $0.id == id }) else { return }
        guard loans[index].ownerId == currentMemberID else { throw LedgerError.notOwner }
        let previous = loans[index]
        loans[index].name = trimmed
        loans[index].balanceMinor = balanceMinor
        loans[index].annualRate = annualRate.map { Money.rateString($0) }
        loans[index].status = balanceMinor == 0 ? .paidOff : .active
        loans[index].updatedAt = Date()
        do {
            try await session?.saveLoan(loans[index])
        } catch {
            loans[index] = previous
            throw error
        }
    }

    func logPayment(
        loanId: String,
        amountMinor: Int,
        date: Date,
        accountId: String
    ) async throws {
        guard amountMinor > 0 else { throw LedgerError.amountMustBePositive }
        guard date <= Date() else { throw LedgerError.paymentDateInFuture }
        guard let account = account(for: accountId) else { throw LedgerError.accountMissing }
        guard let index = loans.firstIndex(where: { $0.id == loanId }),
              loans[index].ownerId == currentMemberID else {
            throw LedgerError.notOwner
        }
        guard amountMinor <= loans[index].balanceMinor else { throw LedgerError.paymentExceedsBalance }

        let quote = try await loanPaymentQuote(to: account.currency)
        let accountDebitMinor = Money.convertedMinorUnits(amountMinor: amountMinor, rate: quote.rate)
        let loanName = loans[index].name
        let previousBalance = loans[index].balanceMinor
        let previousStatus = loans[index].status
        let adjustmentID = UUID().uuidString

        let payment = LoanPayment(
            id: UUID().uuidString,
            loanId: loanId,
            amountMinor: amountMinor,
            date: date,
            accountId: accountId,
            accountAmountMinor: accountDebitMinor,
            accountCurrency: account.currency,
            lockedRate: Money.rateString(quote.rate),
            rateSource: quote.source,
            rateTimestamp: quote.fetchedAt,
            adjustmentId: adjustmentID,
            ownerId: currentMemberID,
            createdAt: Date()
        )
        loanPayments.append(payment)
        loans[index].balanceMinor -= amountMinor
        loans[index].status = loans[index].balanceMinor == 0 ? .paidOff : .active
        loans[index].updatedAt = Date()

        do {
            try await session?.savePayment(payment)
            try await session?.saveLoan(loans[index])
        } catch {
            loanPayments.removeAll { $0.id == payment.id }
            if let current = loans.firstIndex(where: { $0.id == loanId }) {
                loans[current].balanceMinor = previousBalance
                loans[current].status = previousStatus
            }
            try? await session?.deleteLoanPayment(payment)
            throw error
        }

        do {
            try await addAccountAdjustment(
                id: adjustmentID,
                accountId: accountId,
                amountMinor: -accountDebitMinor,
                date: date,
                note: "Loan payment: \(loanName)"
            )
        } catch {
            loanPayments.removeAll { $0.id == payment.id }
            accountAdjustments.removeAll { $0.id == adjustmentID }
            if let current = loans.firstIndex(where: { $0.id == loanId }) {
                loans[current].balanceMinor = previousBalance
                loans[current].status = previousStatus
                loans[current].updatedAt = Date()
                try? await session?.saveLoan(loans[current])
            }
            try? await session?.deleteLoanPayment(payment)
            throw error
        }
    }

    func updateLoanPayment(
        paymentId: String,
        amountMinor: Int,
        date: Date,
        accountId: String
    ) async throws {
        guard amountMinor > 0 else { throw LedgerError.amountMustBePositive }
        guard date <= Date() else { throw LedgerError.paymentDateInFuture }
        guard let account = account(for: accountId) else { throw LedgerError.accountMissing }
        guard let paymentIndex = loanPayments.firstIndex(where: { $0.id == paymentId }) else { return }
        let original = loanPayments[paymentIndex]
        guard original.ownerId == currentMemberID else { throw LedgerError.notOwner }
        guard let loanIndex = loans.firstIndex(where: { $0.id == original.loanId }),
              loans[loanIndex].ownerId == currentMemberID else {
            throw LedgerError.notOwner
        }
        let maximum = loans[loanIndex].balanceMinor + original.amountMinor
        guard amountMinor <= maximum else { throw LedgerError.paymentExceedsBalance }

        let reopenRate = original.accountId != accountId
            || !Calendar.current.isDate(original.date, inSameDayAs: date)
            || original.lockedRate == nil
        let quote: ExchangeRateQuote
        if account.currency == baseCurrency {
            quote = .identity(account.currency)
        } else if reopenRate || original.accountCurrency != account.currency {
            quote = try await rateService.quote(
                from: baseCurrency,
                to: account.currency,
                manualOverrides: manualRateOverrides
            )
        } else {
            quote = ExchangeRateQuote(
                from: baseCurrency,
                to: account.currency,
                rate: Money.decimalRate(original.lockedRate ?? "") ?? 1,
                source: original.rateSource ?? .automatic,
                effectiveDate: original.rateTimestamp,
                fetchedAt: original.rateTimestamp ?? Date()
            )
        }

        let accountDebitMinor = Money.convertedMinorUnits(amountMinor: amountMinor, rate: quote.rate)
        let adjustmentID = UUID().uuidString
        let previousBalance = loans[loanIndex].balanceMinor
        let previousStatus = loans[loanIndex].status
        let newBalance = previousBalance + original.amountMinor - amountMinor

        let newPayment = LoanPayment(
            id: original.id,
            loanId: original.loanId,
            amountMinor: amountMinor,
            date: date,
            accountId: accountId,
            accountAmountMinor: accountDebitMinor,
            accountCurrency: account.currency,
            lockedRate: Money.rateString(quote.rate),
            rateSource: quote.source,
            rateTimestamp: quote.fetchedAt,
            adjustmentId: adjustmentID,
            ownerId: original.ownerId,
            createdAt: original.createdAt
        )
        let oldAdjustment = accountAdjustments.first { $0.id == original.adjustmentId }
        let newAdjustment = AccountAdjustment(
            id: adjustmentID,
            accountId: accountId,
            amountMinor: -accountDebitMinor,
            date: date,
            note: "Loan payment: \(loans[loanIndex].name)",
            ownerId: currentMemberID,
            createdAt: Date()
        )

        let previousLoans = loans
        let previousPayments = loanPayments
        let previousAdjustments = accountAdjustments

        loanPayments[paymentIndex] = newPayment
        loans[loanIndex].balanceMinor = newBalance
        loans[loanIndex].status = newBalance == 0 ? .paidOff : .active
        loans[loanIndex].updatedAt = Date()
        accountAdjustments.append(newAdjustment)

        do {
            try await session?.savePayment(newPayment)
            try await session?.saveLoan(loans[loanIndex])
            try await session?.saveAccountAdjustment(newAdjustment)
            if let oldAdjustment {
                try await session?.deleteAccountAdjustment(oldAdjustment)
                accountAdjustments.removeAll { $0.id == oldAdjustment.id }
            }
        } catch {
            loans = previousLoans
            loanPayments = previousPayments
            accountAdjustments = previousAdjustments
            try? await session?.savePayment(original)
            if let originalLoan = previousLoans.first(where: { $0.id == original.loanId }) {
                try? await session?.saveLoan(originalLoan)
            }
            try? await session?.deleteAccountAdjustment(newAdjustment)
            if let oldAdjustment {
                try? await session?.saveAccountAdjustment(oldAdjustment)
            }
            throw error
        }
    }

    func deleteLoanPayment(id: String) async throws {
        guard let index = loanPayments.firstIndex(where: { $0.id == id }) else { return }
        let payment = loanPayments[index]
        guard payment.ownerId == currentMemberID else { throw LedgerError.notOwner }
        guard let loanIndex = loans.firstIndex(where: { $0.id == payment.loanId }),
              loans[loanIndex].ownerId == currentMemberID else {
            throw LedgerError.notOwner
        }

        let previousLoans = loans
        let previousPayments = loanPayments
        let previousAdjustments = accountAdjustments
        let adjustment = accountAdjustments.first { $0.id == payment.adjustmentId }

        loanPayments.remove(at: index)
        loans[loanIndex].balanceMinor += payment.amountMinor
        loans[loanIndex].status = loans[loanIndex].balanceMinor == 0 ? .paidOff : .active
        loans[loanIndex].updatedAt = Date()
        if let adjustment {
            accountAdjustments.removeAll { $0.id == adjustment.id }
        }

        do {
            try await session?.saveLoan(loans[loanIndex])
            try await session?.deleteLoanPayment(payment)
            if let adjustment {
                try await session?.deleteAccountAdjustment(adjustment)
            }
        } catch {
            loans = previousLoans
            loanPayments = previousPayments
            accountAdjustments = previousAdjustments
            try? await session?.saveLoan(previousLoans[loanIndex])
            try? await session?.savePayment(payment)
            if let adjustment {
                try? await session?.saveAccountAdjustment(adjustment)
            }
            throw error
        }
    }

    func deleteLoan(id: String) async throws {
        guard let loan = loans.first(where: { $0.id == id }) else { return }
        guard loan.ownerId == currentMemberID else { throw LedgerError.notOwner }

        let payments = loanPayments.filter { $0.loanId == id }
        let adjustmentIDs = Set(payments.compactMap(\.adjustmentId))
        let adjustments = accountAdjustments.filter { adjustmentIDs.contains($0.id) }
        let previousLoans = loans
        let previousPayments = loanPayments
        let previousAdjustments = accountAdjustments

        loans.removeAll { $0.id == id }
        loanPayments.removeAll { $0.loanId == id }
        accountAdjustments.removeAll { adjustmentIDs.contains($0.id) }

        do {
            for payment in payments {
                try await session?.deleteLoanPayment(payment)
            }
            for adjustment in adjustments {
                try await session?.deleteAccountAdjustment(adjustment)
            }
            try await session?.deleteLoan(loan)
        } catch {
            loans = previousLoans
            loanPayments = previousPayments
            accountAdjustments = previousAdjustments
            try? await session?.saveLoan(loan)
            for payment in payments {
                try? await session?.savePayment(payment)
            }
            for adjustment in adjustments {
                try? await session?.saveAccountAdjustment(adjustment)
            }
            throw error
        }
    }

    private func loanPaymentQuote(to currency: CurrencyCode) async throws -> ExchangeRateQuote {
        if currency == baseCurrency {
            return .identity(currency)
        }
        return try await rateService.quote(
            from: baseCurrency,
            to: currency,
            manualOverrides: manualRateOverrides
        )
    }

    func dismissBudgetAlert() {
        activeBudgetAlert = nil
    }

    func evaluateBudgetAlerts() {
        guard !currentMemberID.isEmpty else { return }
        guard currentMember?.remindersEnabled == true else { return }
        let month = currentMonthKey
        let memberBudgets = budgets.filter { $0.ownerId == currentMemberID && $0.month == month }
        guard !memberBudgets.isEmpty else { return }

        let storageKey = "moneyflo.overBudgetEpisodes.\(currentMemberID)"
        var episodes = Set(UserDefaults.standard.stringArray(forKey: storageKey) ?? [])
        let progress = BudgetEngine.personalProgress(
            budgets: memberBudgets,
            transactions: transactions,
            categories: categories,
            month: month
        )

        for item in progress {
            if item.isOverBudget {
                guard !episodes.contains(item.budget.id) else { continue }
                episodes.insert(item.budget.id)
                let name = item.category?.name ?? "Category"
                let overspend = Money.formatted(minor: item.overspendMinor, currency: baseCurrency)
                activeBudgetAlert = BudgetAlert(
                    id: item.budget.id,
                    title: Theme.copy("\(name) budget exceeded", "\(name) over the line"),
                    message: Theme.copy(
                        "You are over by \(overspend).",
                        "You're \(overspend) past the line."
                    )
                )
                let identifier = "budget-\(item.budget.id)-\(UUID().uuidString)"
                if !isDemoMode {
                    Task {
                        await notificationService.postBudgetExceeded(
                            identifier: identifier,
                            categoryName: name,
                            currency: baseCurrency,
                            budgetMinor: item.budget.limitMinor,
                            spentMinor: item.spentMinor,
                            overspendMinor: item.overspendMinor
                        )
                    }
                }
            } else {
                episodes.remove(item.budget.id)
            }
        }
        UserDefaults.standard.set(Array(episodes), forKey: storageKey)
    }

    func toggleReminders(_ enabled: Bool) {
        guard let index = members.firstIndex(where: { $0.id == currentMemberID }) else { return }
        members[index].remindersEnabled = enabled
        if !enabled {
            activeBudgetAlert = nil
        }
        let member = members[index]
        if let session {
            Task { try? await session.saveMember(member) }
        }
    }

    // MARK: - Private money chat

    var allChatMessages: [ChatMessage] {
        var seen = Set<String>()
        return (chatMessages + olderChatMessages)
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.createdAt < $1.createdAt }
    }

    var hasPendingChatConfirmation: Bool {
        allChatMessages.contains { $0.actionStatus == .pending }
    }

    private var chatAccountKey: String {
        "moneyflo.chat.lastAccount.\(currentMemberID)"
    }

    var chatDefaultAccountID: String? {
        guard !currentMemberID.isEmpty else { return accounts.first?.id }
        if let saved = UserDefaults.standard.string(forKey: chatAccountKey),
           accounts.contains(where: { $0.id == saved }) {
            return saved
        }
        return accounts.first(where: { $0.ownerId == currentMemberID })?.id
            ?? accounts.first?.id
    }

    private func rememberChatAccount(_ id: String) {
        guard !currentMemberID.isEmpty, !id.isEmpty else { return }
        UserDefaults.standard.set(id, forKey: chatAccountKey)
    }

    func sendChatMessage(text: String) async throws {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let draft = MoneyChatParser.draft(
            text: trimmed,
            categories: categories,
            accounts: accounts,
            defaultAccountId: chatDefaultAccountID
        )
        let message = ChatMessage(
            id: UUID().uuidString,
            ownerId: currentMemberID,
            text: trimmed,
            kind: .text,
            receiptFilename: nil,
            createdAt: Date(),
            draft: draft,
            actionStatus: draft == nil ? .none : .pending,
            transactionId: nil
        )
        chatMessages.insert(message, at: 0)
        do {
            try await session?.saveChatMessage(message)
        } catch {
            chatMessages.removeAll { $0.id == message.id }
            throw error
        }
        if let accountId = draft?.accountId {
            rememberChatAccount(accountId)
        }
    }

    func sendChatReceipt(imageData: Data) async throws {
        guard !currentMemberID.isEmpty else { return }
        let messageID = UUID().uuidString
        let filename = ChatReceiptStore.save(
            imageData: imageData,
            uid: currentMemberID,
            messageID: messageID
        )
        let scan = await ReceiptScanner.scan(imageData: imageData)
        let draft = MoneyChatParser.receiptDraft(
            ocrText: scan.text,
            merchant: scan.merchant,
            totalMinor: scan.totalMinor,
            date: scan.date,
            categories: categories,
            accounts: accounts,
            defaultAccountId: chatDefaultAccountID
        )
        let message = ChatMessage(
            id: messageID,
            ownerId: currentMemberID,
            text: scan.merchant ?? "Receipt",
            kind: .receipt,
            receiptFilename: filename,
            createdAt: Date(),
            draft: draft,
            actionStatus: .pending,
            transactionId: nil
        )
        chatMessages.insert(message, at: 0)
        do {
            try await session?.saveChatMessage(message)
        } catch {
            chatMessages.removeAll { $0.id == message.id }
            ChatReceiptStore.delete(filename: filename, uid: currentMemberID)
            throw error
        }
        if !draft.accountId.isEmpty {
            rememberChatAccount(draft.accountId)
        }
    }

    func confirmChatAction(
        messageId: String,
        type: EntryType,
        amountMinor: Int,
        accountId: String,
        categoryId: String,
        date: Date,
        description: String
    ) async throws {
        guard amountMinor > 0 else { throw LedgerError.amountMustBePositive }
        guard let message = allChatMessages.first(where: { $0.id == messageId }),
              message.actionStatus == .pending else { return }

        let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines)
        let transaction = try await addTransaction(
            type: type,
            amountMinor: amountMinor,
            date: date,
            accountId: accountId,
            categoryId: categoryId,
            description: trimmed.isEmpty ? "Money Chat" : trimmed,
            note: "From Money Chat"
        )
        let draft = ChatTransactionDraft(
            type: type,
            amountMinor: amountMinor,
            accountId: accountId,
            categoryId: categoryId,
            date: date,
            description: trimmed
        )
        guard let updated = mutateChatMessage(id: messageId, {
            $0.actionStatus = .confirmed
            $0.transactionId = transaction.id
            $0.draft = draft
        }) else { return }
        rememberChatAccount(accountId)
        if let session {
            try? await session.saveChatMessage(updated)
        }
    }

    func dismissChatAction(messageId: String) async {
        guard let updated = mutateChatMessage(id: messageId, {
            $0.actionStatus = .dismissed
        }) else { return }
        if let session {
            try? await session.saveChatMessage(updated)
        }
    }

    func deleteChatMessage(id: String) async throws {
        guard let message = allChatMessages.first(where: { $0.id == id }) else { return }
        if let session {
            try await session.deleteChatMessage(message)
        }
        chatMessages.removeAll { $0.id == id }
        olderChatMessages.removeAll { $0.id == id }
        ChatReceiptStore.delete(filename: message.receiptFilename, uid: currentMemberID)
    }

    func clearChat() async {
        let messages = allChatMessages
        chatMessages = []
        olderChatMessages = []
        ChatReceiptStore.deleteAll(uid: currentMemberID)
        guard let session else { return }
        for message in messages {
            try? await session.deleteChatMessage(message)
        }
    }

    func loadOlderChatMessages() async {
        guard let session else { return }
        let existing = allChatMessages
        guard let oldest = existing.map(\.createdAt).min() else { return }
        guard let fetched = try? await session.fetchOlderChatMessages(before: oldest) else { return }
        let known = Set(existing.map(\.id))
        let newMessages = fetched.filter { !known.contains($0.id) }
        olderChatMessages = (olderChatMessages + newMessages)
            .sorted { $0.createdAt > $1.createdAt }
    }

    @discardableResult
    private func mutateChatMessage(
        id: String,
        _ mutate: (inout ChatMessage) -> Void
    ) -> ChatMessage? {
        if let index = chatMessages.firstIndex(where: { $0.id == id }) {
            mutate(&chatMessages[index])
            return chatMessages[index]
        }
        if let index = olderChatMessages.firstIndex(where: { $0.id == id }) {
            mutate(&olderChatMessages[index])
            return olderChatMessages[index]
        }
        return nil
    }

    // MARK: - Bills

    /// The currency the bill's amount and payments are stored in.
    func billCurrency(for bill: Bill) -> CurrencyCode {
        account(for: bill.accountId)?.currency ?? baseCurrency
    }

    func billDueDate(for bill: Bill, today: Date = Date()) -> Date {
        BillEngine.currentDueDate(for: bill, payments: billPayments, today: today)
    }

    func billStatus(for bill: Bill, today: Date = Date()) -> BillStatus {
        BillEngine.status(for: bill, payments: billPayments, today: today)
    }

    func addBill(
        name: String,
        amountMinor: Int,
        dueDate: Date,
        recurrence: BillRecurrence,
        categoryId: String,
        accountId: String,
        reminderDaysBefore: Int,
        remindersEnabled: Bool
    ) async throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LedgerError.billNameRequired }
        guard amountMinor > 0 else { throw LedgerError.amountMustBePositive }
        guard account(for: accountId) != nil else { throw LedgerError.accountMissing }
        guard let category = category(for: categoryId), category.type == .expense else {
            throw LedgerError.categoryTypeMismatch
        }
        let now = Date()
        let bill = Bill(
            id: UUID().uuidString,
            name: trimmed,
            amountMinor: amountMinor,
            dueDate: Calendar.current.startOfDay(for: dueDate),
            recurrence: recurrence,
            categoryId: categoryId,
            accountId: accountId,
            reminderDaysBefore: max(0, reminderDaysBefore),
            remindersEnabled: remindersEnabled,
            ownerId: currentMemberID,
            createdAt: now,
            updatedAt: now
        )
        bills.append(bill)
        do {
            try await session?.saveBill(bill)
        } catch {
            bills.removeAll { $0.id == bill.id }
            throw error
        }
        rescheduleBillReminders(requestAuthorization: bill.remindersEnabled)
    }

    func deleteBill(_ bill: Bill) async throws {
        guard bills.contains(where: { $0.id == bill.id }) else { return }
        guard bill.ownerId == currentMemberID else { throw LedgerError.notOwner }
        let previous = bills
        bills.removeAll { $0.id == bill.id }
        do {
            try await session?.deleteBill(bill)
        } catch {
            bills = previous
            throw error
        }
        rescheduleBillReminders()
    }

    /// Marks the bill's current due occurrence as paid and records the matching
    /// expense transaction in the ledger.
    func payBill(_ bill: Bill) async throws {
        guard let current = bills.first(where: { $0.id == bill.id }) else {
            throw LedgerError.billNotFound
        }
        guard current.ownerId == currentMemberID else { throw LedgerError.notOwner }
        let dueDate = billDueDate(for: current)
        let key = BillEngine.periodKey(for: dueDate, recurrence: current.recurrence)
        guard !billPayments.contains(where: { $0.billId == current.id && $0.periodKey == key }) else {
            return
        }
        guard account(for: current.accountId) != nil else { throw LedgerError.accountMissing }
        guard let category = category(for: current.categoryId), category.type == .expense else {
            throw LedgerError.categoryTypeMismatch
        }

        let transaction = try await addTransaction(
            type: .expense,
            amountMinor: current.amountMinor,
            date: Date(),
            accountId: current.accountId,
            categoryId: current.categoryId,
            description: current.name,
            note: "Bill payment"
        )

        let now = Date()
        let payment = BillPayment(
            id: UUID().uuidString,
            billId: current.id,
            periodKey: key,
            dueDate: dueDate,
            amountMinor: current.amountMinor,
            paidById: currentMemberID,
            paidAt: now,
            transactionId: transaction.id,
            ownerId: currentMemberID,
            createdAt: now
        )
        billPayments.append(payment)
        do {
            try await session?.saveBillPayment(payment)
        } catch {
            billPayments.removeAll { $0.id == payment.id }
            try? await deleteTransaction(id: transaction.id)
            throw error
        }
        rescheduleBillReminders()
    }

    /// Reconciles scheduled local notifications with the current bill state.
    func rescheduleBillReminders(requestAuthorization: Bool = false) {
        guard !isDemoMode else { return }
        let today = Date()
        let requests: [BillReminderRequest] = bills.compactMap { bill in
            guard bill.remindersEnabled else { return nil }
            let due = billDueDate(for: bill, today: today)
            if bill.recurrence == .once {
                let key = BillEngine.periodKey(for: due, recurrence: .once)
                if billPayments.contains(where: { $0.billId == bill.id && $0.periodKey == key }) {
                    return nil
                }
            }
            guard let fireDate = BillEngine.reminderDate(for: bill, dueDate: due),
                  fireDate > today else { return nil }

            let shown = displayAmount(minor: bill.amountMinor, currency: billCurrency(for: bill))
            let amount = Money.formatted(minor: shown.amountMinor, currency: shown.currency)
            let body: String
            if bill.reminderDaysBefore <= 0 {
                body = "\(bill.name) (\(amount)) is due today."
            } else {
                body = "\(bill.name) (\(amount)) is due on \(due.formatted(date: .abbreviated, time: .omitted))."
            }
            return BillReminderRequest(
                identifier: "bill-reminder-\(bill.id)-\(BillEngine.periodKey(for: due, recurrence: bill.recurrence))",
                title: "Bill reminder",
                body: body,
                fireDate: fireDate
            )
        }
        Task {
            await notificationService.rescheduleBillReminders(
                requests,
                requestingAuthorization: requestAuthorization
            )
        }
    }

    // MARK: - Receivables

    func receivableReceivedMinor(_ receivable: Receivable) -> Int {
        ReceivableEngine.receivedMinor(for: receivable, payments: receivablePayments)
    }

    func receivableOutstandingMinor(_ receivable: Receivable) -> Int {
        ReceivableEngine.outstandingMinor(for: receivable, payments: receivablePayments)
    }

    @discardableResult
    private func addAccountAdjustment(
        id: String = UUID().uuidString,
        accountId: String,
        amountMinor: Int,
        date: Date,
        note: String
    ) async throws -> AccountAdjustment {
        let adjustment = AccountAdjustment(
            id: id,
            accountId: accountId,
            amountMinor: amountMinor,
            date: date,
            note: note,
            ownerId: currentMemberID,
            createdAt: Date()
        )
        accountAdjustments.append(adjustment)
        do {
            try await session?.saveAccountAdjustment(adjustment)
        } catch {
            accountAdjustments.removeAll { $0.id == adjustment.id }
            throw error
        }
        return adjustment
    }

    private func removeAccountAdjustment(_ adjustment: AccountAdjustment) async {
        accountAdjustments.removeAll { $0.id == adjustment.id }
        try? await session?.deleteAccountAdjustment(adjustment)
    }

    func addReceivable(
        name: String,
        amountMinor: Int,
        date: Date,
        note: String?,
        accountId: String?
    ) async throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LedgerError.receivableNameRequired }
        guard amountMinor > 0 else { throw LedgerError.amountMustBePositive }
        if let accountId, account(for: accountId) == nil {
            throw LedgerError.accountMissing
        }
        let now = Date()
        let receivable = Receivable(
            id: UUID().uuidString,
            name: trimmed,
            amountMinor: amountMinor,
            date: date,
            note: note?.isEmpty == true ? nil : note,
            accountId: accountId,
            status: .active,
            ownerId: currentMemberID,
            createdAt: now,
            updatedAt: now
        )
        receivables.append(receivable)
        do {
            try await session?.saveReceivable(receivable)
        } catch {
            receivables.removeAll { $0.id == receivable.id }
            throw error
        }
        if let accountId {
            do {
                try await addAccountAdjustment(
                    accountId: accountId,
                    amountMinor: -amountMinor,
                    date: date,
                    note: "Money lent: \(trimmed)"
                )
            } catch {
                receivables.removeAll { $0.id == receivable.id }
                try? await session?.deleteReceivable(receivable)
                throw error
            }
        }
    }

    func recordReceivablePayment(
        receivableId: String,
        amountMinor: Int,
        date: Date,
        note: String?,
        accountId: String
    ) async throws {
        guard amountMinor > 0 else { throw LedgerError.amountMustBePositive }
        guard date <= Date() else { throw LedgerError.paymentDateInFuture }
        guard account(for: accountId) != nil else { throw LedgerError.accountMissing }
        guard let index = receivables.firstIndex(where: { $0.id == receivableId }),
              receivables[index].ownerId == currentMemberID else {
            throw LedgerError.notOwner
        }
        let previousReceivable = receivables[index]
        let outstanding = receivableOutstandingMinor(previousReceivable)
        guard amountMinor <= outstanding else { throw LedgerError.paymentExceedsBalance }

        let payment = ReceivablePayment(
            id: UUID().uuidString,
            receivableId: receivableId,
            amountMinor: amountMinor,
            date: date,
            note: note?.isEmpty == true ? nil : note,
            accountId: accountId,
            ownerId: currentMemberID,
            createdAt: Date()
        )
        receivablePayments.append(payment)
        receivables[index].status = outstanding - amountMinor == 0 ? .settled : .active
        receivables[index].updatedAt = Date()

        do {
            try await session?.saveReceivablePayment(payment)
            try await session?.saveReceivable(receivables[index])
        } catch {
            receivablePayments.removeAll { $0.id == payment.id }
            if let current = receivables.firstIndex(where: { $0.id == receivableId }) {
                receivables[current] = previousReceivable
            }
            try? await session?.deleteReceivablePayment(payment)
            throw error
        }

        do {
            try await addAccountAdjustment(
                accountId: accountId,
                amountMinor: amountMinor,
                date: date,
                note: "Received: \(previousReceivable.name)"
            )
        } catch {
            receivablePayments.removeAll { $0.id == payment.id }
            if let current = receivables.firstIndex(where: { $0.id == receivableId }) {
                receivables[current] = previousReceivable
            }
            try? await session?.deleteReceivablePayment(payment)
            try? await session?.saveReceivable(previousReceivable)
            throw error
        }
    }

    func deleteReceivable(id: String) async throws {
        guard let receivable = receivables.first(where: { $0.id == id }) else { return }
        guard receivable.ownerId == currentMemberID else { throw LedgerError.notOwner }
        guard !receivablePayments.contains(where: { $0.receivableId == id }) else {
            throw LedgerError.receivableInUse
        }
        let previous = receivables
        var reversal: AccountAdjustment?
        if let accountId = receivable.accountId {
            do {
                reversal = try await addAccountAdjustment(
                    accountId: accountId,
                    amountMinor: receivable.amountMinor,
                    date: Date(),
                    note: "Receivable deleted: \(receivable.name)"
                )
            } catch {
                throw error
            }
        }
        receivables.removeAll { $0.id == id }
        do {
            try await session?.deleteReceivable(receivable)
        } catch {
            receivables = previous
            if let reversal {
                await removeAccountAdjustment(reversal)
            }
            throw error
        }
    }

    // MARK: - Net worth

    /// Overdue and due-soon bills, used for in-app reminders.
    var attentionBills: [Bill] {
        bills
            .filter { [BillStatus.overdue, BillStatus.dueSoon].contains(billStatus(for: $0)) }
            .sorted { billDueDate(for: $0) < billDueDate(for: $1) }
    }

    func netWorthSummary() -> NetWorthSummary {
        let target = effectiveDisplayCurrency
        var assets = 0
        var skipped: Set<CurrencyCode> = []

        func convert(_ minor: Int, _ currency: CurrencyCode) -> Int? {
            if currency == target { return minor }
            guard target == displayCurrency,
                  let rate = ratesToDisplay[currency] else { return nil }
            return Money.convertedMinorUnits(amountMinor: minor, rate: rate)
        }

        for balance in accountBalances {
            if let converted = convert(balance.balanceMinor, balance.account.currency) {
                assets += converted
            } else {
                skipped.insert(balance.account.currency)
            }
        }

        let activeLoans = loans.filter { $0.status == .active && $0.balanceMinor > 0 }
        let loanTotal = activeLoans.reduce(0) { $0 + $1.balanceMinor }
        let liabilities: Int
        if let converted = convert(loanTotal, baseCurrency) {
            liabilities = converted
        } else {
            liabilities = 0
            skipped.insert(baseCurrency)
        }

        var receivablesDisplay = 0
        let outstandingReceivables = receivables.reduce(0) {
            $0 + receivableOutstandingMinor($1)
        }
        if outstandingReceivables > 0 {
            if let converted = convert(outstandingReceivables, baseCurrency) {
                assets += converted
                receivablesDisplay = converted
            } else {
                skipped.insert(baseCurrency)
            }
        }

        return NetWorthSummary(
            assetsMinor: assets,
            liabilitiesMinor: liabilities,
            netWorthMinor: assets - liabilities,
            receivablesMinor: receivablesDisplay,
            currency: target,
            skippedCurrencies: skipped.sorted { $0.rawValue < $1.rawValue }
        )
    }

    /// Averages the last `months` months that have transactions, excluding the
    /// partial current month when there is any earlier history.
    func savingsHabit(months: Int = 3) -> SavingsHabit {
        let keys = Set(transactions.map { Money.monthKey(for: $0.date) })
        let previous = keys.filter { $0 < currentMonthKey }.sorted(by: >).prefix(months)
        let chosen: [String]
        if !previous.isEmpty {
            chosen = Array(previous)
        } else if keys.contains(currentMonthKey) {
            chosen = [currentMonthKey]
        } else {
            chosen = []
        }
        guard !chosen.isEmpty else {
            return SavingsHabit(
                averageIncomeMinor: 0,
                averageExpensesMinor: 0,
                averageNetMinor: 0,
                monthsUsed: 0
            )
        }
        let chosenSet = Set(chosen)
        let monthly = transactions.filter { chosenSet.contains(Money.monthKey(for: $0.date)) }
        let income = monthly.filter { $0.type == .income }.reduce(0) { $0 + $1.baseAmountMinor }
        let expenses = monthly.filter { $0.type == .expense }.reduce(0) { $0 + $1.baseAmountMinor }
        let count = chosen.count
        return SavingsHabit(
            averageIncomeMinor: income / count,
            averageExpensesMinor: expenses / count,
            averageNetMinor: (income - expenses) / count,
            monthsUsed: count
        )
    }

    func millionPlan() -> MillionPlan {
        let summary = netWorthSummary()
        let habit = savingsHabit()
        let shown = displayAmount(fromBase: habit.averageNetMinor)
        let monthlySavings = shown.currency == summary.currency ? shown.amountMinor : 0
        return NetWorthEngine.plan(
            netWorthMinor: summary.netWorthMinor,
            monthlySavingsMinor: monthlySavings
        )
    }

    static func live() -> AppEnvironment {
        AppEnvironment(
            household: Household(
                id: "",
                memberUids: [],
                baseCurrency: .CAD,
                createdBy: "",
                createdAt: Date(),
                invite: nil,
                activityStartedAt: nil
            ),
            members: [],
            accounts: [],
            categories: [],
            transactions: [],
            transfers: [],
            budgets: [],
            goals: [],
            contributions: [],
            loans: [],
            loanPayments: [],
            currentMemberID: "",
            isFirebaseConfigured: true
        )
    }

    // MARK: - Demo data

    static func demo(isFirebaseConfigured: Bool) -> AppEnvironment {
        let now = Date()
        let calendar = Calendar.current
        let memberA = "member-parvathi"
        let memberB = "member-partner"

        let household = Household(
            id: "demo-household",
            memberUids: [memberA, memberB],
            baseCurrency: .CAD,
            createdBy: memberA,
            createdAt: now,
            invite: nil,
            activityStartedAt: now
        )

        let members = [
            MemberProfile.new(id: memberA, displayName: "Parvathi", displayCurrency: .CAD, createdAt: now),
            MemberProfile.new(id: memberB, displayName: "Partner", displayCurrency: .INR, createdAt: now)
        ]

        let accounts = [
            Account(id: "acct-cad-checking", name: "Everyday Checking", type: .checking, currency: .CAD, openingBalanceMinor: 250_000, openingDate: now.addingTimeInterval(-30 * 86_400), ownerId: memberA, createdAt: now, updatedAt: now),
            Account(id: "acct-cad-savings", name: "Savings", type: .savings, currency: .CAD, openingBalanceMinor: 500_000, openingDate: now.addingTimeInterval(-30 * 86_400), ownerId: memberA, createdAt: now, updatedAt: now),
            Account(id: "acct-cad-credit", name: "Visa Rewards", type: .creditCard, currency: .CAD, openingBalanceMinor: -45_000, openingDate: now.addingTimeInterval(-30 * 86_400), ownerId: memberA, createdAt: now, updatedAt: now),
            Account(id: "acct-inr-savings", name: "India Savings", type: .savings, currency: .INR, openingBalanceMinor: 10_000_000, openingDate: now.addingTimeInterval(-30 * 86_400), ownerId: memberB, createdAt: now, updatedAt: now)
        ]

        let categories = [
            Category(id: "cat-groceries", name: "Groceries", emoji: "🛒", type: .expense, isDefault: true, ownerId: nil, active: true),
            Category(id: "cat-rent", name: "Rent", emoji: "🏠", type: .expense, isDefault: true, ownerId: nil, active: true),
            Category(id: "cat-transport", name: "Transport", emoji: "🚗", type: .expense, isDefault: true, ownerId: nil, active: true),
            Category(id: "cat-dining", name: "Dining", emoji: "🍰", type: .expense, isDefault: true, ownerId: nil, active: true),
            Category(id: "cat-utilities", name: "Utilities", emoji: "💡", type: .expense, isDefault: true, ownerId: nil, active: true),
            Category(id: "cat-shopping", name: "Shopping", emoji: "🛍️", type: .expense, isDefault: true, ownerId: nil, active: true),
            Category(id: "cat-subscriptions", name: "Subscriptions", emoji: "🎧", type: .expense, isDefault: true, ownerId: nil, active: true),
            Category(id: "cat-health", name: "Health", emoji: "💪", type: .expense, isDefault: true, ownerId: nil, active: true),
            Category(id: "cat-salary", name: "Salary", emoji: "💰", type: .income, isDefault: true, ownerId: nil, active: true),
            Category(id: "cat-freelance", name: "Freelance", emoji: "💻", type: .income, isDefault: true, ownerId: nil, active: true)
        ]

        func day(_ offset: Int) -> Date {
            calendar.date(byAdding: .day, value: offset, to: now) ?? now
        }

        func tx(
            _ type: EntryType,
            _ amountMinor: Int,
            _ accountId: String,
            _ categoryId: String,
            _ description: String,
            _ ownerId: String,
            _ date: Date,
            rate: Decimal = 1
        ) -> Transaction {
            Transaction(
                id: UUID().uuidString,
                type: type,
                amountMinor: amountMinor,
                date: date,
                accountId: accountId,
                categoryId: categoryId,
                description: description,
                note: nil,
                ownerId: ownerId,
                baseCurrency: .CAD,
                lockedRate: Money.rateString(rate),
                baseAmountMinor: Money.convertedMinorUnits(amountMinor: amountMinor, rate: rate),
                rateSource: .automatic,
                rateTimestamp: date,
                createdAt: date,
                updatedAt: date
            )
        }

        let month = Money.monthKey(for: now)
        let transactions = [
            tx(.income, 400_000, "acct-cad-checking", "cat-salary", "Monthly salary", memberA, day(-1)),
            tx(.income, 60_000, "acct-cad-checking", "cat-freelance", "Side hustle payout", memberA, day(-2)),
            tx(.expense, 150_000, "acct-cad-checking", "cat-rent", Theme.copy("Rent, Bestie", "Rent"), memberA, day(-1)),
            tx(.expense, 5_000, "acct-cad-checking", "cat-groceries", "Grocery haul", memberA, day(-6)),
            tx(.expense, 9_000, "acct-cad-checking", "cat-groceries", "Costco run", memberA, day(-8)),
            tx(.expense, 3_000, "acct-cad-checking", "cat-transport", "Transit pass", memberA, day(-4)),
            tx(.expense, 14_000, "acct-cad-checking", "cat-transport", "Road trip fuel", memberA, day(-5)),
            tx(.expense, 12_000, "acct-cad-checking", "cat-shopping", "Retail therapy haul", memberA, day(-3)),
            tx(.expense, 1_199, "acct-cad-checking", "cat-subscriptions", "Spotify & chill", memberA, day(-4)),
            tx(.expense, 2_500, "acct-cad-checking", "cat-health", "Pilates class", memberA, day(-3)),
            tx(.expense, 4_000, "acct-cad-checking", "cat-groceries", "Weekly shop", memberB, day(-3)),
            tx(.expense, 6_500, "acct-cad-savings", "cat-dining", "Dinner out", memberB, day(-2)),
            tx(.expense, 2_000, "acct-cad-savings", "cat-dining", "Coffee date", memberB, day(-1)),
            tx(.expense, 6_500, "acct-cad-checking", "cat-shopping", "New sneakers", memberB, day(-1)),
            tx(.expense, 150_000, "acct-inr-savings", "cat-groceries", "India groceries", memberA, day(-1), rate: Decimal(string: "0.01535") ?? 0),
            // Last month's activity gives the habits card a real average.
            tx(.income, 400_000, "acct-cad-checking", "cat-salary", "Last month salary", memberA, day(-32)),
            tx(.expense, 150_000, "acct-cad-checking", "cat-rent", "Last month rent", memberA, day(-32)),
            tx(.expense, 7_500, "acct-cad-checking", "cat-groceries", "Last month groceries", memberA, day(-34)),
            tx(.expense, 5_000, "acct-cad-savings", "cat-dining", "Last month date night", memberA, day(-30)),
            tx(.expense, 6_000, "acct-cad-checking", "cat-transport", "Last month gas", memberA, day(-29))
        ]

        let transfers = [
            Transfer(
                id: UUID().uuidString,
                sourceAccountId: "acct-cad-checking",
                destinationAccountId: "acct-cad-savings",
                sourceAmountMinor: 50_000,
                sourceCurrency: .CAD,
                destinationAmountMinor: 50_000,
                destinationCurrency: .CAD,
                lockedRate: "1",
                rateSource: .automatic,
                rateTimestamp: day(-10),
                date: day(-10),
                note: "Monthly savings",
                ownerId: memberA,
                createdAt: day(-10),
                updatedAt: day(-10)
            )
        ]

        let budgets = [
            MonthlyBudget(id: MonthlyBudget.documentID(ownerId: memberA, categoryId: "cat-groceries", month: month), ownerId: memberA, categoryId: "cat-groceries", month: month, limitMinor: 30_000, createdAt: now, updatedAt: now),
            MonthlyBudget(id: MonthlyBudget.documentID(ownerId: memberA, categoryId: "cat-transport", month: month), ownerId: memberA, categoryId: "cat-transport", month: month, limitMinor: 15_000, createdAt: now, updatedAt: now),
            MonthlyBudget(id: MonthlyBudget.documentID(ownerId: memberA, categoryId: "cat-shopping", month: month), ownerId: memberA, categoryId: "cat-shopping", month: month, limitMinor: 10_000, createdAt: now, updatedAt: now),
            MonthlyBudget(id: MonthlyBudget.documentID(ownerId: memberA, categoryId: "cat-subscriptions", month: month), ownerId: memberA, categoryId: "cat-subscriptions", month: month, limitMinor: 2_000, createdAt: now, updatedAt: now),
            MonthlyBudget(id: MonthlyBudget.documentID(ownerId: memberA, categoryId: "cat-health", month: month), ownerId: memberA, categoryId: "cat-health", month: month, limitMinor: 5_000, createdAt: now, updatedAt: now),
            MonthlyBudget(id: MonthlyBudget.documentID(ownerId: memberB, categoryId: "cat-groceries", month: month), ownerId: memberB, categoryId: "cat-groceries", month: month, limitMinor: 20_000, createdAt: now, updatedAt: now),
            MonthlyBudget(id: MonthlyBudget.documentID(ownerId: memberB, categoryId: "cat-dining", month: month), ownerId: memberB, categoryId: "cat-dining", month: month, limitMinor: 10_000, createdAt: now, updatedAt: now),
            MonthlyBudget(id: MonthlyBudget.documentID(ownerId: memberB, categoryId: "cat-shopping", month: month), ownerId: memberB, categoryId: "cat-shopping", month: month, limitMinor: 5_000, createdAt: now, updatedAt: now)
        ]

        let goals = [
            SavingsGoal(id: "goal-emergency", name: "Emergency Fund", emoji: "🛟", targetMinor: 500_000, targetDate: calendar.date(byAdding: .month, value: 8, to: now), ownerId: memberA, status: .active, createdAt: now, updatedAt: now),
            SavingsGoal(id: "goal-vacation", name: "Vacation", emoji: "🌴", targetMinor: 300_000, targetDate: calendar.date(byAdding: .month, value: 6, to: now), ownerId: memberB, status: .active, createdAt: now, updatedAt: now),
            SavingsGoal(id: "goal-retail", name: Theme.copy("Retail Therapy Fund", "Shopping Fund"), emoji: "🛍️", targetMinor: 80_000, targetDate: calendar.date(byAdding: .month, value: 4, to: now), ownerId: memberA, status: .active, createdAt: now, updatedAt: now),
            SavingsGoal(id: "goal-house", name: "House Deposit", emoji: "🏡", targetMinor: 2_000_000, targetDate: calendar.date(byAdding: .month, value: 18, to: now), ownerId: memberA, status: .active, createdAt: now, updatedAt: now)
        ]

        let contributions = [
            GoalContribution(id: UUID().uuidString, goalId: "goal-emergency", amountMinor: 125_000, date: day(-30), note: nil, ownerId: memberA, createdAt: day(-30)),
            GoalContribution(id: UUID().uuidString, goalId: "goal-emergency", amountMinor: 25_000, date: day(-5), note: nil, ownerId: memberA, createdAt: day(-5)),
            GoalContribution(id: UUID().uuidString, goalId: "goal-vacation", amountMinor: 40_000, date: day(-15), note: nil, ownerId: memberB, createdAt: day(-15)),
            GoalContribution(id: UUID().uuidString, goalId: "goal-retail", amountMinor: 35_000, date: day(-10), note: nil, ownerId: memberA, createdAt: day(-10)),
            GoalContribution(id: UUID().uuidString, goalId: "goal-house", amountMinor: 180_000, date: day(-40), note: nil, ownerId: memberA, createdAt: day(-40))
        ]

        let loans = [
            Loan(id: "loan-student", name: "Student Loan", balanceMinor: 110_000, annualRate: "12", ownerId: memberA, status: .active, createdAt: now, updatedAt: now),
            Loan(id: "loan-car", name: "Car Loan", balanceMinor: 200_000, annualRate: "5", ownerId: memberB, status: .active, createdAt: now, updatedAt: now)
        ]

        let loanPayments = [
            LoanPayment(
                id: UUID().uuidString,
                loanId: "loan-student",
                amountMinor: 10_000,
                date: day(-7),
                accountId: "acct-cad-checking",
                ownerId: memberA,
                createdAt: day(-7)
            )
        ]

        let rentDue = day(-2)
        let wifiDue = day(3)
        let spotifyDue = day(9)
        let gymDue = day(-10)
        let bills = [
            Bill(
                id: "bill-rent",
                name: Theme.copy("Rent, Bestie", "Rent"),
                amountMinor: 150_000,
                dueDate: rentDue,
                recurrence: .monthly,
                categoryId: "cat-rent",
                accountId: "acct-cad-checking",
                reminderDaysBefore: 3,
                remindersEnabled: true,
                ownerId: memberA,
                createdAt: now,
                updatedAt: now
            ),
            Bill(
                id: "bill-wifi",
                name: Theme.copy("Wi-Fi & vibes", "Wi-Fi"),
                amountMinor: 6_500,
                dueDate: wifiDue,
                recurrence: .monthly,
                categoryId: "cat-utilities",
                accountId: "acct-cad-checking",
                reminderDaysBefore: 3,
                remindersEnabled: true,
                ownerId: memberA,
                createdAt: now,
                updatedAt: now
            ),
            Bill(
                id: "bill-spotify",
                name: "Spotify Premium",
                amountMinor: 1_199,
                dueDate: spotifyDue,
                recurrence: .monthly,
                categoryId: "cat-subscriptions",
                accountId: "acct-cad-checking",
                reminderDaysBefore: 2,
                remindersEnabled: true,
                ownerId: memberA,
                createdAt: now,
                updatedAt: now
            ),
            Bill(
                id: "bill-gym",
                name: "Gym glow-up",
                amountMinor: 4_500,
                dueDate: gymDue,
                recurrence: .once,
                categoryId: "cat-health",
                accountId: "acct-cad-checking",
                reminderDaysBefore: 0,
                remindersEnabled: true,
                ownerId: memberA,
                createdAt: now,
                updatedAt: now
            )
        ]

        let billPayments = [
            BillPayment(
                id: UUID().uuidString,
                billId: "bill-gym",
                periodKey: BillEngine.periodKey(for: gymDue, recurrence: .once),
                dueDate: gymDue,
                amountMinor: 4_500,
                paidById: memberA,
                paidAt: gymDue,
                transactionId: nil,
                ownerId: memberA,
                createdAt: gymDue
            )
        ]

        let receivables = [
            Receivable(
                id: "rec-sana",
                name: "Sana — concert tickets",
                amountMinor: 12_000,
                date: day(-12),
                note: "Front row, no regrets 🎤",
                accountId: "acct-cad-checking",
                status: .active,
                ownerId: memberA,
                createdAt: day(-12),
                updatedAt: day(-12)
            ),
            Receivable(
                id: "rec-mom",
                name: "Mom — flower delivery",
                amountMinor: 6_000,
                date: day(-20),
                note: "Mother's Day flowers 💐",
                accountId: "acct-cad-checking",
                status: .active,
                ownerId: memberA,
                createdAt: day(-20),
                updatedAt: day(-5)
            ),
            Receivable(
                id: "rec-office",
                name: "Office lunch split",
                amountMinor: 4_500,
                date: day(-9),
                note: "Team sushi 🍣",
                accountId: "acct-cad-checking",
                status: .settled,
                ownerId: memberA,
                createdAt: day(-9),
                updatedAt: day(-4)
            )
        ]

        let receivablePayments = [
            ReceivablePayment(
                id: UUID().uuidString,
                receivableId: "rec-mom",
                amountMinor: 3_000,
                date: day(-5),
                note: "Sent back 💸",
                accountId: "acct-cad-checking",
                ownerId: memberA,
                createdAt: day(-5)
            ),
            ReceivablePayment(
                id: UUID().uuidString,
                receivableId: "rec-office",
                amountMinor: 4_500,
                date: day(-4),
                note: "Paid back",
                accountId: "acct-cad-checking",
                ownerId: memberA,
                createdAt: day(-4)
            )
        ]

        let accountAdjustments = [
            AccountAdjustment(id: UUID().uuidString, accountId: "acct-cad-checking", amountMinor: -12_000, date: day(-12), note: "Money lent: Sana — concert tickets", ownerId: memberA, createdAt: day(-12)),
            AccountAdjustment(id: UUID().uuidString, accountId: "acct-cad-checking", amountMinor: -6_000, date: day(-20), note: "Money lent: Mom — flowers", ownerId: memberA, createdAt: day(-20)),
            AccountAdjustment(id: UUID().uuidString, accountId: "acct-cad-checking", amountMinor: 3_000, date: day(-5), note: "Received: Mom — flowers", ownerId: memberA, createdAt: day(-5)),
            AccountAdjustment(id: UUID().uuidString, accountId: "acct-cad-checking", amountMinor: -4_500, date: day(-9), note: "Money lent: Office lunch", ownerId: memberA, createdAt: day(-9)),
            AccountAdjustment(id: UUID().uuidString, accountId: "acct-cad-checking", amountMinor: 4_500, date: day(-4), note: "Received: Office lunch", ownerId: memberA, createdAt: day(-4)),
            AccountAdjustment(id: UUID().uuidString, accountId: "acct-cad-checking", amountMinor: -10_000, date: day(-7), note: "Loan payment: Student Loan", ownerId: memberA, createdAt: day(-7))
        ]

        let environment = AppEnvironment(
            household: household,
            members: members,
            accounts: accounts,
            categories: categories,
            transactions: transactions,
            transfers: transfers,
            budgets: budgets,
            goals: goals,
            contributions: contributions,
            loans: loans,
            loanPayments: loanPayments,
            bills: bills,
            billPayments: billPayments,
            receivables: receivables,
            receivablePayments: receivablePayments,
            accountAdjustments: accountAdjustments,
            currentMemberID: memberA,
            isFirebaseConfigured: isFirebaseConfigured
        )
        environment.refreshDisplayRates()
        return environment
    }
}
