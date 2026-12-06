import Foundation
import FirebaseFirestore
import FirebaseAuth
import Observation

@MainActor
@Observable
final class LedgerSession {
    enum Phase: Equatable {
        case restoring
        case signedOut
        case needsHousehold
        case ready
    }

    var phase: Phase = .restoring
    var errorMessage: String?
    var householdID: String?
    var lastInvite: HouseholdInvite?
    var isBusy = false

    let authService: AuthService
    @ObservationIgnored weak var environment: AppEnvironment?

    private let householdService = HouseholdService()
    private let repository = FirestoreRepository()
    @ObservationIgnored private var listeners: [ListenerRegistration] = []

    init(environment: AppEnvironment) {
        self.environment = environment
        self.authService = AuthService()
        authService.onAuthStateChanged = { [weak self] user in
            Task { @MainActor in
                self?.handleAuthChange(user)
            }
        }
    }

    var currentUID: String? { authService.uid }
    var currentEmail: String? { authService.email }

    func signIn(email: String, password: String) async throws {
        isBusy = true
        defer { isBusy = false }
        try await authService.signIn(email: email, password: password)
    }

    func signUp(email: String, password: String) async throws {
        isBusy = true
        defer { isBusy = false }
        try await authService.signUp(email: email, password: password)
    }

    func signOut() {
        try? authService.signOut()
        reset()
    }

    func createHousehold(
        displayName: String,
        baseCurrency: CurrencyCode,
        displayCurrency: CurrencyCode
    ) async throws {
        guard let uid = authService.uid else { throw HouseholdError.missingUser }
        isBusy = true
        defer { isBusy = false }
        let household = try await householdService.createHousehold(
            uid: uid,
            displayName: displayName,
            baseCurrency: baseCurrency,
            displayCurrency: displayCurrency
        )
        storeHouseholdID(household.id, for: uid)
        try await loadHousehold(household, uid: uid)
    }

    func joinHousehold(
        displayName: String,
        householdID: String,
        code: String,
        displayCurrency: CurrencyCode
    ) async throws {
        guard let uid = authService.uid, let email = authService.email else {
            throw HouseholdError.missingUser
        }
        isBusy = true
        defer { isBusy = false }
        let household = try await householdService.joinHousehold(
            uid: uid,
            email: email,
            displayName: displayName,
            householdID: householdID.trimmingCharacters(in: .whitespacesAndNewlines),
            code: code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            displayCurrency: displayCurrency
        )
        storeHouseholdID(household.id, for: uid)
        try await loadHousehold(household, uid: uid)
    }

    @discardableResult
    func createInvite(email: String) async throws -> HouseholdInvite {
        guard let householdID, let uid = authService.uid else {
            throw HouseholdError.missingUser
        }
        let invite = try await householdService.createInvite(
            householdID: householdID,
            createdBy: uid,
            email: email
        )
        lastInvite = invite
        return invite
    }

    // MARK: - Writes used by AppEnvironment

    func saveAccount(_ account: Account) async throws {
        guard let householdID else { return }
        try await repository.save(account, at: FirestorePaths.account(householdID, id: account.id))
    }

    func deleteAccount(_ account: Account) async throws {
        guard let householdID else { return }
        try await repository.delete(at: FirestorePaths.account(householdID, id: account.id))
    }

    func saveCategory(_ category: Category) async throws {
        guard let householdID else { return }
        try await repository.save(category, at: FirestorePaths.category(householdID, id: category.id))
    }

    func deleteCategory(_ category: Category) async throws {
        guard let householdID else { return }
        try await repository.delete(at: FirestorePaths.category(householdID, id: category.id))
    }

    func saveTransaction(_ transaction: Transaction) async throws {
        guard let householdID else { return }
        try await repository.save(
            transaction,
            at: FirestorePaths.transaction(householdID, id: transaction.id)
        )
    }

    func deleteTransaction(_ transaction: Transaction) async throws {
        guard let householdID else { return }
        try await repository.delete(at: FirestorePaths.transaction(householdID, id: transaction.id))
    }

    func saveTransfer(_ transfer: Transfer) async throws {
        guard let householdID else { return }
        try await repository.save(
            transfer,
            at: FirestorePaths.transfers(householdID).document(transfer.id)
        )
    }

    func saveBudget(_ budget: MonthlyBudget) async throws {
        guard let householdID else { return }
        try await repository.save(
            budget,
            at: FirestorePaths.budget(householdID, id: budget.id)
        )
    }

    func saveGoal(_ goal: SavingsGoal) async throws {
        guard let householdID else { return }
        try await repository.save(goal, at: FirestorePaths.goal(householdID, id: goal.id))
    }

    func saveContribution(_ contribution: GoalContribution) async throws {
        guard let householdID else { return }
        try await repository.save(
            contribution,
            at: FirestorePaths.goalContributions(householdID).document(contribution.id)
        )
    }

    func saveLoan(_ loan: Loan) async throws {
        guard let householdID else { return }
        try await repository.save(loan, at: FirestorePaths.loan(householdID, id: loan.id))
    }

    func deleteLoan(_ loan: Loan) async throws {
        guard let householdID else { return }
        try await repository.delete(at: FirestorePaths.loan(householdID, id: loan.id))
    }

    func savePayment(_ payment: LoanPayment) async throws {
        guard let householdID else { return }
        try await repository.save(
            payment,
            at: FirestorePaths.loanPayments(householdID).document(payment.id)
        )
    }

    func saveMember(_ member: MemberProfile) async throws {
        guard let householdID else { return }
        try await repository.save(
            member,
            at: FirestorePaths.member(householdID, uid: member.id)
        )
    }

    func saveBill(_ bill: Bill) async throws {
        guard let householdID else { return }
        try await repository.save(bill, at: FirestorePaths.bill(householdID, id: bill.id))
    }

    func deleteBill(_ bill: Bill) async throws {
        guard let householdID else { return }
        try await repository.delete(at: FirestorePaths.bill(householdID, id: bill.id))
    }

    func saveBillPayment(_ payment: BillPayment) async throws {
        guard let householdID else { return }
        try await repository.save(
            payment,
            at: FirestorePaths.billPayments(householdID).document(payment.id)
        )
    }

    func saveReceivable(_ receivable: Receivable) async throws {
        guard let householdID else { return }
        try await repository.save(
            receivable,
            at: FirestorePaths.receivable(householdID, id: receivable.id)
        )
    }

    func deleteReceivable(_ receivable: Receivable) async throws {
        guard let householdID else { return }
        try await repository.delete(
            at: FirestorePaths.receivable(householdID, id: receivable.id)
        )
    }

    func saveReceivablePayment(_ payment: ReceivablePayment) async throws {
        guard let householdID else { return }
        try await repository.save(
            payment,
            at: FirestorePaths.receivablePayments(householdID).document(payment.id)
        )
    }

    func deleteReceivablePayment(_ payment: ReceivablePayment) async throws {
        guard let householdID else { return }
        try await repository.delete(
            at: FirestorePaths.receivablePayments(householdID).document(payment.id)
        )
    }

    func deleteLoanPayment(_ payment: LoanPayment) async throws {
        guard let householdID else { return }
        try await repository.delete(
            at: FirestorePaths.loanPayments(householdID).document(payment.id)
        )
    }

    func saveAccountAdjustment(_ adjustment: AccountAdjustment) async throws {
        guard let householdID else { return }
        try await repository.save(
            adjustment,
            at: FirestorePaths.accountAdjustments(householdID).document(adjustment.id)
        )
    }

    func deleteAccountAdjustment(_ adjustment: AccountAdjustment) async throws {
        guard let householdID else { return }
        try await repository.delete(
            at: FirestorePaths.accountAdjustments(householdID).document(adjustment.id)
        )
    }

    // MARK: - Private member chat

    func saveChatMessage(_ message: ChatMessage) async throws {
        guard let householdID, let uid = authService.uid else { return }
        try await repository.save(
            message,
            at: FirestorePaths.memberChatMessage(householdID, uid: uid, id: message.id)
        )
    }

    func deleteChatMessage(_ message: ChatMessage) async throws {
        guard let householdID, let uid = authService.uid else { return }
        try await repository.delete(
            at: FirestorePaths.memberChatMessage(householdID, uid: uid, id: message.id)
        )
    }

    func fetchOlderChatMessages(before date: Date, limit: Int = 50) async throws -> [ChatMessage] {
        guard let householdID, let uid = authService.uid else { return [] }
        return try await repository.fetch(
            ChatMessage.self,
            query: FirestorePaths.memberChat(householdID, uid: uid)
                .order(by: "createdAt", descending: true)
                .whereField("createdAt", isLessThan: Timestamp(date: date))
                .limit(to: limit)
        )
    }

    // MARK: - Loading

    private func handleAuthChange(_ user: FirebaseAuth.User?) {
        guard let user else {
            reset()
            return
        }
        Task {
            await resolveHousehold(for: user.uid)
        }
    }

    private func resolveHousehold(for uid: String) async {
        phase = .restoring
        errorMessage = nil
        do {
            var hid = UserDefaults.standard.string(forKey: householdKey(for: uid))
            if hid == nil {
                hid = try await householdService.householdID(for: uid)
            }
            guard let hid else {
                phase = .needsHousehold
                return
            }
            guard let household = try await repository.get(Household.self, at: FirestorePaths.household(hid)) else {
                phase = .needsHousehold
                return
            }
            storeHouseholdID(hid, for: uid)
            try await loadHousehold(household, uid: uid)
        } catch {
            errorMessage = error.localizedDescription
            phase = .needsHousehold
        }
    }

    private func loadHousehold(_ household: Household, uid: String) async throws {
        guard let environment else { return }
        householdID = household.id
        environment.household = household
        environment.currentMemberID = uid
        environment.isFirebaseConfigured = true
        environment.syncState = .synced

        let members = try await repository.fetch(
            MemberProfile.self,
            query: FirestorePaths.members(household.id)
        )
        environment.members = members
        environment.applyThemePreference()
        environment.refreshDisplayRates()
        attachListeners(householdID: household.id)
        phase = .ready
    }

    private func attachListeners(householdID: String) {
        detachListeners()
        guard let environment else { return }

        listeners.append(householdService.observeHousehold(
            householdID,
            onError: { [weak self] error in
                Task { @MainActor in self?.environment?.reportSyncFailure(error) }
            },
            onMetadata: { [weak self] metadata in
                Task { @MainActor in
                    self?.environment?.updateSyncState(
                        hasPendingWrites: metadata.hasPendingWrites,
                        isFromCache: metadata.isFromCache
                    )
                }
            }
        ) { [weak self] household in
            Task { @MainActor in
                guard let household else { return }
                self?.environment?.household = household
                self?.environment?.refreshDisplayRates()
                self?.environment?.publishMonthlySummarySnapshot()
            }
        })

        listeners.append(householdService.observeMembers(
            householdID,
            onError: { [weak self] error in
                Task { @MainActor in self?.environment?.reportSyncFailure(error) }
            },
            onMetadata: { [weak self] metadata in
                Task { @MainActor in
                    self?.environment?.updateSyncState(
                        hasPendingWrites: metadata.hasPendingWrites,
                        isFromCache: metadata.isFromCache
                    )
                }
            }
        ) { [weak self] members in
            Task { @MainActor in
                self?.environment?.members = members
                self?.environment?.refreshDisplayRates()
                self?.environment?.publishMonthlySummarySnapshot()
            }
        })

        listeners.append(trackedListen(Account.self, query: FirestorePaths.accounts(householdID)) { [weak self] accounts in
            Task { @MainActor in
                self?.environment?.accounts = accounts
                self?.environment?.refreshDisplayRates()
            }
        })

        listeners.append(trackedListen(Category.self, query: FirestorePaths.categories(householdID)) { [weak self] categories in
            Task { @MainActor in
                var merged = categories
                // Households created before Retail Therapy existed get the
                // shopping category added in memory for both partners.
                if !merged.contains(where: { $0.id == "default-shopping" }) {
                    merged.append(
                        Category(
                            id: "default-shopping",
                            name: "Shopping",
                            emoji: "🛍️",
                            type: .expense,
                            isDefault: true,
                            ownerId: nil,
                            active: true
                        )
                    )
                }
                self?.environment?.categories = merged
            }
        })

        listeners.append(trackedListen(Transaction.self, query: FirestorePaths.transactions(householdID).order(by: "date", descending: true)) { [weak self] transactions in
            Task { @MainActor in
                self?.environment?.transactions = transactions
                self?.environment?.publishMonthlySummarySnapshot()
            }
        })

        listeners.append(trackedListen(Transfer.self, query: FirestorePaths.transfers(householdID).order(by: "date", descending: true)) { [weak self] transfers in
            Task { @MainActor in
                self?.environment?.transfers = transfers
            }
        })

        listeners.append(trackedListen(MonthlyBudget.self, query: FirestorePaths.budgets(householdID)) { [weak self] budgets in
            Task { @MainActor in
                self?.environment?.budgets = budgets
            }
        })

        listeners.append(trackedListen(SavingsGoal.self, query: FirestorePaths.goals(householdID)) { [weak self] goals in
            Task { @MainActor in
                self?.environment?.goals = goals
            }
        })

        listeners.append(trackedListen(GoalContribution.self, query: FirestorePaths.goalContributions(householdID)) { [weak self] contributions in
            Task { @MainActor in
                self?.environment?.contributions = contributions
            }
        })

        listeners.append(trackedListen(Loan.self, query: FirestorePaths.loans(householdID)) { [weak self] loans in
            Task { @MainActor in
                self?.environment?.loans = loans
            }
        })

        listeners.append(trackedListen(LoanPayment.self, query: FirestorePaths.loanPayments(householdID)) { [weak self] payments in
            Task { @MainActor in
                self?.environment?.loanPayments = payments
            }
        })

        listeners.append(trackedListen(Bill.self, query: FirestorePaths.bills(householdID)) { [weak self] bills in
            Task { @MainActor in
                self?.environment?.bills = bills
                self?.environment?.rescheduleBillReminders()
            }
        })

        listeners.append(trackedListen(BillPayment.self, query: FirestorePaths.billPayments(householdID)) { [weak self] payments in
            Task { @MainActor in
                self?.environment?.billPayments = payments
                self?.environment?.rescheduleBillReminders()
            }
        })

        listeners.append(trackedListen(Receivable.self, query: FirestorePaths.receivables(householdID)) { [weak self] receivables in
            Task { @MainActor in
                self?.environment?.receivables = receivables
            }
        })

        listeners.append(trackedListen(ReceivablePayment.self, query: FirestorePaths.receivablePayments(householdID)) { [weak self] payments in
            Task { @MainActor in
                self?.environment?.receivablePayments = payments
            }
        })

        listeners.append(trackedListen(AccountAdjustment.self, query: FirestorePaths.accountAdjustments(householdID)) { [weak self] adjustments in
            Task { @MainActor in
                self?.environment?.accountAdjustments = adjustments
            }
        })

        let chatQuery = FirestorePaths.memberChat(householdID, uid: environment.currentMemberID)
            .order(by: "createdAt", descending: true)
            .limit(to: 50)
        listeners.append(trackedListen(ChatMessage.self, query: chatQuery) { [weak self] messages in
            Task { @MainActor in
                self?.environment?.chatMessages = messages
            }
        })

        environment.syncState = .synced
    }

    private func trackedListen<T: Decodable>(
        _ type: T.Type,
        query: Query,
        onChange: @escaping ([T]) -> Void
    ) -> ListenerRegistration {
        repository.listen(
            type,
            query: query,
            onError: { [weak self] error in
                Task { @MainActor in
                    self?.environment?.reportSyncFailure(error)
                }
            },
            onMetadata: { [weak self] metadata in
                Task { @MainActor in
                    self?.environment?.updateSyncState(
                        hasPendingWrites: metadata.hasPendingWrites,
                        isFromCache: metadata.isFromCache
                    )
                }
            },
            onChange: onChange
        )
    }

    private func detachListeners() {
        listeners.forEach { $0.remove() }
        listeners.removeAll()
    }

    private func reset() {
        detachListeners()
        phase = .signedOut
        householdID = nil
        lastInvite = nil
        errorMessage = nil
        environment?.resetForSignedOut()
    }

    private func storeHouseholdID(_ id: String, for uid: String) {
        UserDefaults.standard.set(id, forKey: householdKey(for: uid))
    }

    private func householdKey(for uid: String) -> String {
        "moneyflo.householdID.\(uid)"
    }
}
