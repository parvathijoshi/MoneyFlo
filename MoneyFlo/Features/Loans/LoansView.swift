import SwiftUI

struct LoansView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var showAddLoan = false
    @State private var paymentLoan: Loan?
    @State private var editingLoan: Loan?
    @State private var historyLoan: Loan?
    @State private var loanPendingDelete: Loan?
    @State private var errorMessage = ""
    @State private var showError = false
    @State private var targetDate = Calendar.current.date(byAdding: .month, value: 12, to: Date()) ?? Date()
    @State private var plannedText = "500"

    private var scopedLoans: [Loan] {
        let owners = Set(environment.scopeOwnerIDs)
        return environment.loans.filter { owners.contains($0.ownerId) }
    }

    private var activeLoans: [Loan] {
        scopedLoans.filter { $0.status == .active && $0.balanceMinor > 0 }
    }

    private var totalDebtMinor: Int {
        activeLoans.reduce(0) { $0 + $1.balanceMinor }
    }

    private var targetMonths: Int {
        max(1, Money.monthsBetween(start: Date(), end: targetDate))
    }

    private var requiredMonthlyMinor: Int {
        LoanPlanner.requiredMonthlyForTarget(loans: activeLoans, targetMonths: targetMonths)
    }

    private var plannedMinor: Int {
        guard let value = Decimal(string: plannedText, locale: Locale(identifier: "en_US_POSIX")) else { return 0 }
        return Money.minorUnits(value)
    }

    private var projection: LoanPayoffProjection {
        LoanPlanner.projection(loans: activeLoans, monthlyContributionMinor: plannedMinor)
    }

    var body: some View {
        @Bindable var environment = environment
        List {
            Section {
                ProfileSwitch(scope: $environment.profileScope)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
            }

            Section("The damage") {
                let shownTotal = environment.displayAmount(fromBase: totalDebtMinor)
                CurrencyText(amountMinor: shownTotal.amountMinor, currency: shownTotal.currency)
                    .font(.title2.bold())
                Text("\(environment.profileScope.displayName) scope · \(activeLoans.count) active loan\(activeLoans.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section(Theme.copy("Damage control plan", "Cleanup plan")) {
                DatePicker("Target payoff date", selection: $targetDate, displayedComponents: .date)
                HStack {
                    Text("Monthly contribution (\(environment.baseCurrency.rawValue))")
                    Spacer()
                    TextField("0.00", text: $plannedText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }

                HStack {
                    Text("Needed for target")
                    Spacer()
                    let shownNeeded = environment.displayAmount(fromBase: requiredMonthlyMinor)
                    CurrencyText(amountMinor: shownNeeded.amountMinor, currency: shownNeeded.currency)
                        .font(.headline)
                }

                if activeLoans.isEmpty {
                    Text(Theme.copy("Add a debt to build your comeback plan", "Add a debt and build the comeback."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else if let months = projection.projectedMonths, let date = projection.projectedDate {
                    Text("Projected payoff: \(date.formatted(date: .abbreviated, time: .omitted)) · \(months) month\(months == 1 ? "" : "s")")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else if projection.neverPaysOff {
                    Text("This doesn't even cover interest — the debt will never pay off")
                        .font(.footnote)
                        .foregroundStyle(.red)
                    if let minimum = projection.minimumMonthlyContributionMinor {
                        Text("Try at least \(environment.formattedFromBase(minor: minimum)) per month.")
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }

            Section("Loans") {
                if scopedLoans.isEmpty {
                    Text(Theme.copy("No debt in this era", "No debt. Stay dangerous."))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(scopedLoans) { loan in
                        loanRow(loan)
                            .swipeActions(edge: .trailing) {
                                if loan.ownerId == environment.currentMemberID {
                                    Button(role: .destructive) {
                                        loanPendingDelete = loan
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                    Button {
                                        editingLoan = loan
                                    } label: {
                                        Label("Edit", systemImage: "pencil")
                                    }
                                    .tint(Theme.primary)
                                }
                            }
                    }
                }
            }
        }
        .themedScreen()
        .navigationTitle(Theme.copy("Damage Control", "Damage Report"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAddLoan = true
                } label: {
                    Label("New damage", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddLoan) {
            AddLoanView()
        }
        .sheet(item: $editingLoan) { loan in
            AddLoanView(editing: loan)
        }
        .sheet(item: $paymentLoan) { loan in
            LoanPaymentView(loan: loan)
        }
        .sheet(item: $historyLoan) { loan in
            LoanHistoryView(loan: loan)
        }
        .confirmationDialog(
            "Delete this loan?",
            isPresented: Binding(
                get: { loanPendingDelete != nil },
                set: { if !$0 { loanPendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete loan", role: .destructive) {
                if let loan = loanPendingDelete {
                    deleteLoan(loan)
                }
                loanPendingDelete = nil
            }
            Button("Cancel", role: .cancel) {
                loanPendingDelete = nil
            }
        } message: {
            Text("This removes the payment history and reverses any linked account debits.")
        }
        .alert("Couldn't delete", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }

    private func deleteLoan(_ loan: Loan) {
        Task {
            do {
                try await environment.deleteLoan(id: loan.id)
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }

    private func loanRow(_ loan: Loan) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(loan.name).font(.headline)
                Spacer()
                let shown = environment.displayAmount(fromBase: loan.balanceMinor)
                CurrencyText(amountMinor: shown.amountMinor, currency: shown.currency)
                    .font(.subheadline.weight(.semibold))
            }
            HStack {
                Text(environment.memberName(for: loan.ownerId))
                Text("·")
                Text(loan.annualRate.map { "\($0)%" } ?? "0%")
                Spacer()
                Text(loan.status == .paidOff ? "Paid off" : "Active")
                    .foregroundStyle(loan.status == .paidOff ? .green : .secondary)
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                if loan.ownerId == environment.currentMemberID && loan.status == .active {
                    Button("Pay it down") {
                        paymentLoan = loan
                    }
                    .buttonStyle(.bordered)
                }
                Button("History") {
                    historyLoan = loan
                }
                .buttonStyle(.bordered)
            }
            .font(.footnote)
            .padding(.top, 4)
        }
        .padding(.vertical, 4)
    }
}

private struct AddLoanView: View {
    let editing: Loan?

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var balanceText: String
    @State private var rateText: String
    @State private var showError = false
    @State private var errorMessage = ""

    init(editing: Loan? = nil) {
        self.editing = editing
        _name = State(initialValue: editing?.name ?? "")
        _balanceText = State(
            initialValue: editing.map {
                NSDecimalNumber(decimal: Money.decimal(minor: $0.balanceMinor)).stringValue
            } ?? ""
        )
        _rateText = State(initialValue: editing?.annualRate ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Loan name", text: $name)
                AmountField(title: "Outstanding balance", text: $balanceText)
                TextField("Annual interest rate (optional)", text: $rateText)
                    .keyboardType(.decimalPad)
                Text("Leave the rate empty for a 0% loan.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .themedScreen()
            .navigationTitle(editing == nil ? Theme.copy("New Damage", "New Debt") : "Edit Damage")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.isEmpty || balanceText.isEmpty)
                }
            }
            .alert("Couldn't save", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private func save() {
        guard let decimal = Decimal(string: balanceText, locale: Locale(identifier: "en_US_POSIX")) else {
            errorMessage = LedgerError.amountMustBePositive.localizedDescription
            showError = true
            return
        }
        Task {
            do {
                if let editing {
                    try await environment.updateLoan(
                        id: editing.id,
                        name: name,
                        balanceMinor: Money.minorUnits(decimal),
                        annualRate: rateText.isEmpty ? nil : Money.decimalRate(rateText)
                    )
                } else {
                    try await environment.addLoan(
                        name: name,
                        balanceMinor: Money.minorUnits(decimal),
                        annualRate: rateText.isEmpty ? nil : Money.decimalRate(rateText)
                    )
                }
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }
}

private struct LoanPaymentView: View {
    let loan: Loan
    let editing: LoanPayment?

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var amountText: String
    @State private var date: Date
    @State private var accountID: String
    @State private var showError = false
    @State private var errorMessage = ""

    init(loan: Loan, editing: LoanPayment? = nil) {
        self.loan = loan
        self.editing = editing
        _amountText = State(
            initialValue: editing.map {
                NSDecimalNumber(decimal: Money.decimal(minor: $0.amountMinor)).stringValue
            } ?? ""
        )
        _date = State(initialValue: editing?.date ?? Date())
        _accountID = State(initialValue: editing?.accountId ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Outstanding: \(environment.formattedFromBase(minor: loan.balanceMinor))")
                        .font(.headline)
                    AmountField(title: "Payment amount", text: $amountText)
                    DatePicker("Date", selection: $date, in: ...Date(), displayedComponents: .date)
                    Picker("Pay from account", selection: $accountID) {
                        ForEach(environment.accounts) { account in
                            Text("\(account.name) (\(account.currency.rawValue))").tag(account.id)
                        }
                    }
                } footer: {
                    Text("The payment reduces both the loan balance and the selected account's balance. Cross-currency payments use a rate locked when you save. It doesn't count as spending.")
                }
            }
            .themedScreen()
            .navigationTitle(editing == nil ? "Pay It Down" : "Edit Payment")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(amountText.isEmpty || accountID.isEmpty)
                }
            }
            .onAppear {
                if accountID.isEmpty {
                    accountID = environment.accounts.first?.id ?? ""
                }
            }
            .alert("Couldn't save", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private func save() {
        guard let decimal = Decimal(string: amountText, locale: Locale(identifier: "en_US_POSIX")) else {
            errorMessage = LedgerError.amountMustBePositive.localizedDescription
            showError = true
            return
        }
        Task {
            do {
                if let editing {
                    try await environment.updateLoanPayment(
                        paymentId: editing.id,
                        amountMinor: Money.minorUnits(decimal),
                        date: date,
                        accountId: accountID
                    )
                } else {
                    try await environment.logPayment(
                        loanId: loan.id,
                        amountMinor: Money.minorUnits(decimal),
                        date: date,
                        accountId: accountID
                    )
                }
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }
}

private struct LoanHistoryView: View {
    let loan: Loan

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var showingAddPayment = false
    @State private var editingPayment: LoanPayment?
    @State private var pendingDelete: LoanPayment?
    @State private var errorMessage = ""
    @State private var showError = false

    private var liveLoan: Loan {
        environment.loans.first { $0.id == loan.id } ?? loan
    }

    private var payments: [LoanPayment] {
        environment.loanPayments
            .filter { $0.loanId == loan.id }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent(
                        "Outstanding",
                        value: environment.formattedFromBase(minor: liveLoan.balanceMinor)
                    )
                    LabeledContent("Payments", value: "\(payments.count)")
                }

                Section("Payment history") {
                    if payments.isEmpty {
                        Text("No payments recorded yet.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(payments) { payment in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(environment.formattedFromBase(minor: payment.amountMinor))
                                        .font(.headline)
                                    Spacer()
                                    Text(payment.date, style: .date)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                if let accountId = payment.accountId,
                                   let account = environment.account(for: accountId) {
                                    HStack(spacing: 4) {
                                        Image(systemName: "banknote")
                                        Text(account.name)
                                        if let debit = payment.accountAmountMinor {
                                            Text("· \(Money.formatted(minor: debit, currency: account.currency))")
                                        }
                                    }
                                    .font(.caption)
                                    .foregroundStyle(.secondary)

                                    if account.currency != environment.baseCurrency,
                                       let rate = payment.lockedRate {
                                        Text("Locked rate \(rate)")
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                    }
                                } else {
                                    Text("Planning-only payment (no account linked)")
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            .swipeActions(edge: .trailing) {
                                if payment.ownerId == environment.currentMemberID {
                                    Button(role: .destructive) {
                                        pendingDelete = payment
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                    Button {
                                        editingPayment = payment
                                    } label: {
                                        Label("Edit", systemImage: "pencil")
                                    }
                                    .tint(Theme.primary)
                                }
                            }
                        }
                    }
                }
            }
            .themedScreen()
            .navigationTitle("Payment History")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if liveLoan.ownerId == environment.currentMemberID && liveLoan.status == .active {
                        Button {
                            showingAddPayment = true
                        } label: {
                            Label("Add payment", systemImage: "plus")
                        }
                    }
                }
            }
            .sheet(isPresented: $showingAddPayment) {
                LoanPaymentView(loan: liveLoan)
            }
            .sheet(item: $editingPayment) { payment in
                LoanPaymentView(loan: liveLoan, editing: payment)
            }
            .confirmationDialog(
                "Delete this payment?",
                isPresented: Binding(
                    get: { pendingDelete != nil },
                    set: { if !$0 { pendingDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete payment", role: .destructive) {
                    if let payment = pendingDelete {
                        delete(payment)
                    }
                    pendingDelete = nil
                }
                Button("Cancel", role: .cancel) {
                    pendingDelete = nil
                }
            } message: {
                Text("The loan balance and any linked account balance will be restored.")
            }
            .alert("Couldn't delete", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private func delete(_ payment: LoanPayment) {
        Task {
            do {
                try await environment.deleteLoanPayment(id: payment.id)
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }
}
