import SwiftUI

struct AccountsView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var showAddAccount = false
    @State private var editingAccount: Account?
    @State private var errorMessage: String?
    @State private var showError = false

    var body: some View {
        List {
            Section {
                totalBalanceCard
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                if environment.accountBalances.isEmpty {
                    Text(Theme.copy("No money pots yet — add your first one", "No stashes yet — add your first one"))
                        .foregroundStyle(.secondary)
                }
                ForEach(environment.accountBalances) { balance in
                    let shown = environment.displayAmount(
                        minor: balance.balanceMinor,
                        currency: balance.account.currency
                    )
                    Button {
                        if balance.account.ownerId == environment.currentMemberID {
                            editingAccount = balance.account
                        }
                    } label: {
                        HStack {
                            Image(systemName: balance.account.type.systemImage)
                                .foregroundStyle(.secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(balance.account.name)
                                Text("\(balance.account.type.displayName) · \(environment.memberName(for: balance.account.ownerId))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(Money.formatted(minor: shown.amountMinor, currency: shown.currency))
                                    .monospacedDigit()
                                    .font(.subheadline.weight(.semibold))
                                if shown.converted {
                                    Text(Money.formatted(minor: balance.balanceMinor, currency: balance.account.currency))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Image(systemName: balance.account.ownerId == environment.currentMemberID ? "chevron.right" : "lock")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text(Theme.copy("Money pots", "Stashes"))
            } footer: {
                Text(Theme.copy("Tap a money pot you own to edit its details, opening balance, or reconcile its balance", "Tap a stash you own to edit it, set its opening balance, or reconcile it."))
            }
        }
        .themedScreen()
        .navigationTitle(Theme.copy("Money Pots", "Stashes"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAddAccount = true
                } label: {
                    Label(Theme.copy("New money pot", "New stash"), systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddAccount) {
            AddAccountView()
        }
        .sheet(item: $editingAccount) { account in
            EditAccountView(account: account)
        }
        .alert("Couldn't complete that", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var totalDisplayMinor: Int {
        environment.accountBalances.reduce(0) { partial, balance in
            let shown = environment.displayAmount(
                minor: balance.balanceMinor,
                currency: balance.account.currency
            )
            return partial + shown.amountMinor
        }
    }

    private var totalBalanceCard: some View {
        let foreground = Theme.isDark ? Color.black : Color.white
        return VStack(alignment: .leading, spacing: 5) {
            Text("TOTAL BALANCE")
                .font(.caption2.weight(.semibold))
                .tracking(1.6)
                .foregroundStyle(foreground.opacity(0.68))
            Text(
                Money.formatted(
                    minor: totalDisplayMinor,
                    currency: environment.effectiveDisplayCurrency
                )
            )
            .font(.system(size: 34, weight: .bold, design: .default))
            .monospacedDigit()
            .foregroundStyle(foreground)
            .lineLimit(1)
            .minimumScaleFactor(0.55)
            Text("Across \(environment.accountBalances.count) stashes")
                .font(.caption)
                .foregroundStyle(foreground.opacity(0.68))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Theme.primary, Theme.primaryDeep],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Theme.heroText.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: Theme.primary.opacity(0.22), radius: 16, x: 0, y: 8)
    }
}

private struct AddAccountView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var type: AccountType = .checking
    @State private var currency: CurrencyCode = .CAD
    @State private var openingText = ""
    @State private var errorMessage = ""
    @State private var showError = false
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("Account name", text: $name)
                Picker("Type", selection: $type) {
                    ForEach(AccountType.allCases) { accountType in
                        Text(accountType.displayName).tag(accountType)
                    }
                }
                Picker("Currency", selection: $currency) {
                    ForEach(CurrencyCode.allCases) { code in
                        Text(code.rawValue).tag(code)
                    }
                }
                AmountField(title: "Opening balance", text: $openingText)
            }
            .themedScreen()
            .navigationTitle(Theme.copy("New Money Pot", "New Stash"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.isEmpty || openingText.isEmpty || isSaving)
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
        guard let decimal = Decimal(string: openingText, locale: Locale(identifier: "en_US_POSIX")) else {
            errorMessage = "Enter a valid opening balance."
            showError = true
            return
        }
        isSaving = true
        Task {
            do {
                try await environment.addAccount(
                    name: name,
                    type: type,
                    currency: currency,
                    openingBalanceMinor: Money.minorUnits(decimal)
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

private struct EditAccountView: View {
    let account: Account
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var type: AccountType
    @State private var openingText: String
    @State private var reconciliationText = ""
    @State private var showDeleteConfirmation = false
    @State private var errorMessage = ""
    @State private var showError = false
    @State private var isSaving = false
    @State private var isAdjusting = false

    init(account: Account) {
        self.account = account
        _name = State(initialValue: account.name)
        _type = State(initialValue: account.type)
        _openingText = State(initialValue: NSDecimalNumber(decimal: Money.decimal(minor: account.openingBalanceMinor)).stringValue)
    }

    private var liveAccount: Account {
        environment.accounts.first { $0.id == account.id } ?? account
    }

    private var currentBalanceMinor: Int {
        environment.accountBalances.first { $0.account.id == account.id }?.balanceMinor
            ?? liveAccount.openingBalanceMinor
    }

    private var activityItems: [AccountAdjustment] {
        environment.accountAdjustments
            .filter { $0.accountId == account.id }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Account name", text: $name)
                    Picker("Type", selection: $type) {
                        ForEach(AccountType.allCases) { accountType in
                            Text(accountType.displayName).tag(accountType)
                        }
                    }
                    LabeledContent("Currency", value: liveAccount.currency.rawValue)
                    AmountField(title: "Opening balance", text: $openingText)
                } footer: {
                    Text("The opening balance is what the account held when you added it. The account currency cannot change after activity exists.")
                }

                Section {
                    LabeledContent(
                        "Current balance",
                        value: Money.formatted(minor: currentBalanceMinor, currency: liveAccount.currency)
                    )
                    HStack {
                        TextField("Set current balance", text: $reconciliationText)
                            .keyboardType(.decimalPad)
                        Button("Apply") {
                            adjustBalance()
                        }
                        .disabled(reconciliationText.isEmpty || isAdjusting || isSaving)
                    }
                } header: {
                    Text("Reconcile")
                } footer: {
                    Text("Enter the balance your bank shows. The difference is recorded as a reconciliation adjustment and never counts as income or spending.")
                }

                Section {
                    if activityItems.isEmpty {
                        Text("No non-spending activity yet.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(activityItems) { adjustment in
                            HStack(alignment: .top, spacing: 10) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(adjustment.note ?? "Balance adjustment")
                                        .font(.subheadline)
                                    Text(adjustment.date, style: .date)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(
                                    Money.formatted(
                                        minor: adjustment.amountMinor,
                                        currency: liveAccount.currency
                                    )
                                )
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(adjustment.amountMinor >= 0 ? Theme.income : Theme.expense)
                            }
                        }
                    }
                } header: {
                    Text("Account activity")
                } footer: {
                    Text("Loan payments and other non-spending movements appear here. They affect the balance but never count as income or spending.")
                }

                Section {
                    Button("Delete account", role: .destructive) {
                        showDeleteConfirmation = true
                    }
                }
            }
            .themedScreen()
            .navigationTitle(Theme.copy("Edit Money Pot", "Edit Stash"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.isEmpty || openingText.isEmpty || isSaving)
                }
            }
            .confirmationDialog("Delete this account?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
                Button("Delete account", role: .destructive) { delete() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Accounts with transactions, transfers, or bills cannot be deleted.")
            }
            .alert("Couldn't save", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private func save() {
        guard let decimal = Decimal(string: openingText, locale: Locale(identifier: "en_US_POSIX")) else {
            errorMessage = "Enter a valid opening balance."
            showError = true
            return
        }
        isSaving = true
        Task {
            do {
                try await environment.updateAccount(
                    id: account.id,
                    name: name,
                    type: type,
                    openingBalanceMinor: Money.minorUnits(decimal)
                )
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
            isSaving = false
        }
    }

    private func adjustBalance() {
        guard let decimal = Decimal(string: reconciliationText, locale: Locale(identifier: "en_US_POSIX")) else {
            errorMessage = "Enter a valid balance."
            showError = true
            return
        }
        isAdjusting = true
        Task {
            do {
                try await environment.adjustAccountBalance(
                    id: account.id,
                    to: Money.minorUnits(decimal)
                )
                reconciliationText = ""
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
            isAdjusting = false
        }
    }

    private func delete() {
        Task {
            do {
                try await environment.deleteAccount(id: account.id)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }
}
