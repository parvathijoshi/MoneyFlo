import SwiftUI

struct BillsView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var showAddBill = false
    @State private var pendingPayment: Bill?
    @State private var errorMessage = ""
    @State private var showError = false

    private var attentionBills: [Bill] {
        environment.bills
            .filter { [.overdue, .dueSoon].contains(environment.billStatus(for: $0)) }
            .sorted { environment.billDueDate(for: $0) < environment.billDueDate(for: $1) }
    }

    private var otherBills: [Bill] {
        let attention = Set(attentionBills.map(\.id))
        return environment.bills
            .filter { !attention.contains($0.id) }
            .sorted { environment.billDueDate(for: $0) < environment.billDueDate(for: $1) }
    }

    var body: some View {
        List {
            Section {
                if attentionBills.isEmpty {
                    Text(Theme.copy("All caught up — you're slaying", "All caught up. Nothing due."))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(attentionBills) { bill in
                        row(for: bill)
                    }
                }
            } header: {
                Label("Reminders", systemImage: "bell.badge")
            } footer: {
                Text("Overdue and soon-due bills appear here. Each bill can also send a local notification before its due date.")
            }

            Section(Theme.copy("All the fees", "The bills")) {
                if environment.bills.isEmpty {
                    Text(Theme.copy("Add your first adulting fee", "Add your first bill."))
                        .foregroundStyle(.secondary)
                } else if otherBills.isEmpty {
                    Text("Nothing else due.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(otherBills) { bill in
                        row(for: bill)
                    }
                }
            }
        }
        .themedScreen()
        .navigationTitle(Theme.copy("Adulting Fees", "Bills"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAddBill = true
                } label: {
                    Label(Theme.copy("Add adulting fee", "Add bill"), systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddBill) {
            AddBillView()
        }
        .confirmationDialog(
            "Mark “\(pendingPayment?.name ?? "bill")” as paid?",
            isPresented: Binding(
                get: { pendingPayment != nil },
                set: { if !$0 { pendingPayment = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(Theme.copy("Paid it", "Paid")) {
                if let bill = pendingPayment {
                    pay(bill)
                }
            }
            Button("Cancel", role: .cancel) {
                pendingPayment = nil
            }
        } message: {
            if let bill = pendingPayment {
                let shown = environment.displayAmount(
                    minor: bill.amountMinor,
                    currency: environment.billCurrency(for: bill)
                )
                let amount = Money.formatted(minor: shown.amountMinor, currency: shown.currency)
                Text("This records an expense of \(amount) from \(environment.account(for: bill.accountId)?.name ?? "the selected account").")
            }
        }
        .alert("Couldn't complete that", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }

    private func row(for bill: Bill) -> some View {
        BillRow(
            bill: bill,
            canPay: bill.ownerId == environment.currentMemberID
        ) {
            pendingPayment = bill
        }
        .swipeActions(edge: .trailing) {
            if bill.ownerId == environment.currentMemberID {
                Button(role: .destructive) {
                    delete(bill)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    private func pay(_ bill: Bill) {
        pendingPayment = nil
        Task {
            do {
                try await environment.payBill(bill)
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }

    private func delete(_ bill: Bill) {
        Task {
            do {
                try await environment.deleteBill(bill)
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }
}

private struct BillRow: View {
    let bill: Bill
    let canPay: Bool
    let onPay: () -> Void

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let status = environment.billStatus(for: bill)
        let due = environment.billDueDate(for: bill)
        let accountCurrency = environment.billCurrency(for: bill)
        let shown = environment.displayAmount(minor: bill.amountMinor, currency: accountCurrency)
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(bill.name)
                    .font(.headline)
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text(Money.formatted(minor: shown.amountMinor, currency: shown.currency))
                        .font(.subheadline.weight(.semibold))
                    if shown.converted {
                        Text(Money.formatted(minor: bill.amountMinor, currency: accountCurrency))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            HStack(spacing: 6) {
                Label(
                    due.formatted(.dateTime.month(.abbreviated).day()),
                    systemImage: "calendar"
                )
                Text("·")
                Text(bill.recurrence.displayName)
                Spacer()
                statusBadge(status)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)

            if bill.remindersEnabled {
                Label(
                    bill.reminderDaysBefore == 0
                        ? "Reminder on the due date"
                        : "Reminder \(bill.reminderDaysBefore) day\(bill.reminderDaysBefore == 1 ? "" : "s") before",
                    systemImage: "bell"
                )
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
            }

            if status != .paid && canPay {
                Button(Theme.copy("Paid it", "Paid"), action: onPay)
                    .font(.footnote)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .padding(.top, 2)
            }
        }
        .padding(.vertical, 4)
    }

    private func statusBadge(_ status: BillStatus) -> some View {
        Text(status.label)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(statusColor(status).opacity(0.15), in: Capsule())
            .foregroundStyle(statusColor(status))
    }

    private func statusColor(_ status: BillStatus) -> Color {
        switch status {
        case .overdue: return .red
        case .dueSoon: return .orange
        case .upcoming: return .secondary
        case .paid: return .green
        }
    }
}

private struct AddBillView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var amountText = ""
    @State private var accountID = ""
    @State private var categoryID = ""
    @State private var dueDate = Date()
    @State private var recurrence: BillRecurrence = .monthly
    @State private var remindersEnabled = true
    @State private var reminderDaysBefore = 3
    @State private var errorMessage = ""
    @State private var showError = false
    @State private var isSaving = false

    private var expenseCategories: [Category] {
        environment.categories.filter { $0.type == .expense && $0.active }
    }

    private var selectedAccountCurrency: CurrencyCode {
        environment.account(for: accountID)?.currency ?? environment.baseCurrency
    }

    private var reminderLabel: String {
        reminderDaysBefore == 0
            ? "On the due date"
            : "\(reminderDaysBefore) day\(reminderDaysBefore == 1 ? "" : "s") before"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Bill") {
                    TextField("Bill name", text: $name)
                    AmountField(title: "Amount (\(selectedAccountCurrency.rawValue))", text: $amountText)
                    Picker("Pay from account", selection: $accountID) {
                        ForEach(environment.accounts) { account in
                            Text("\(account.name) (\(account.currency.rawValue))").tag(account.id)
                        }
                    }
                    Picker("Category", selection: $categoryID) {
                        ForEach(expenseCategories) { category in
                            Text(CategoryVibes.name(for: category)).tag(category.id)
                        }
                    }
                }

                Section("Schedule") {
                    DatePicker("Next due date", selection: $dueDate, displayedComponents: .date)
                    Picker("Repeat", selection: $recurrence) {
                        ForEach(BillRecurrence.allCases) { billRecurrence in
                            Text(billRecurrence.displayName).tag(billRecurrence)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    Toggle("Remind me", isOn: $remindersEnabled)
                    if remindersEnabled {
                        Stepper(value: $reminderDaysBefore, in: 0...14) {
                            Text(reminderLabel)
                        }
                    }
                } header: {
                    Text("Reminder")
                } footer: {
                    Text("A notification is sent at 9:00 AM \(reminderDaysBefore == 0 ? "on the due date" : "\(reminderDaysBefore) day\(reminderDaysBefore == 1 ? "" : "s") before the due date"). Overdue bills also appear in the Reminders section.")
                }
            }
            .themedScreen()
            .navigationTitle(Theme.copy("New Adulting Fee", "New Bill"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(
                            name.isEmpty
                                || amountText.isEmpty
                                || accountID.isEmpty
                                || categoryID.isEmpty
                                || isSaving
                        )
                }
            }
            .onAppear {
                if accountID.isEmpty { accountID = environment.accounts.first?.id ?? "" }
                if categoryID.isEmpty { categoryID = expenseCategories.first?.id ?? "" }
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
        isSaving = true
        Task {
            do {
                try await environment.addBill(
                    name: name,
                    amountMinor: Money.minorUnits(decimal),
                    dueDate: dueDate,
                    recurrence: recurrence,
                    categoryId: categoryID,
                    accountId: accountID,
                    reminderDaysBefore: reminderDaysBefore,
                    remindersEnabled: remindersEnabled
                )
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
            isSaving = false
        }
    }
}
