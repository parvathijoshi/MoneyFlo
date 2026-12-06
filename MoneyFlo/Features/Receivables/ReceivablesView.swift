import SwiftUI

struct ReceivablesView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var showAdd = false
    @State private var paymentTarget: Receivable?
    @State private var errorMessage = ""
    @State private var showError = false

    private var openReceivables: [Receivable] {
        environment.receivables
            .filter { environment.receivableOutstandingMinor($0) > 0 }
            .sorted { $0.date > $1.date }
    }

    private var settledReceivables: [Receivable] {
        environment.receivables
            .filter { environment.receivableOutstandingMinor($0) == 0 }
            .sorted { $0.date > $1.date }
    }

    private var totalOutstandingMinor: Int {
        environment.receivables.reduce(0) {
            $0 + environment.receivableOutstandingMinor($1)
        }
    }

    var body: some View {
        List {
            Section {
                let shown = environment.displayAmount(fromBase: totalOutstandingMinor)
                Text(Money.formatted(minor: shown.amountMinor, currency: shown.currency))
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text("Coming back to you")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("You are owed")
            }

            Section {
                if openReceivables.isEmpty {
                    Text(Theme.copy("No one owes you right now — iconic", "Nobody owes you right now. Clean."))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(openReceivables) { receivable in
                        row(for: receivable)
                    }
                }
            } header: {
                Text("Outstanding")
            }

            if !settledReceivables.isEmpty {
                Section("Settled") {
                    ForEach(settledReceivables) { receivable in
                        row(for: receivable)
                    }
                }
            }
        }
        .themedScreen()
        .navigationTitle(Theme.copy("Comeback Cash", "Collections"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAdd = true
                } label: {
                    Label(Theme.copy("Add comeback cash", "Add receivable"), systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            AddReceivableView()
        }
        .sheet(item: $paymentTarget) { receivable in
            RecordReceiptView(receivable: receivable)
        }
        .alert("Couldn't complete that", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }

    private func row(for receivable: Receivable) -> some View {
        let outstanding = environment.receivableOutstandingMinor(receivable)
        let received = environment.receivableReceivedMinor(receivable)
        let shownOutstanding = environment.displayAmount(fromBase: outstanding)
        let shownTotal = environment.displayAmount(fromBase: receivable.amountMinor)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(receivable.name)
                    .font(.headline)
                Spacer()
                Text(Money.formatted(minor: shownOutstanding.amountMinor, currency: shownOutstanding.currency))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(outstanding > 0 ? .primary : .secondary)
            }

            HStack(spacing: 6) {
                Label(
                    receivable.date.formatted(.dateTime.month(.abbreviated).day()),
                    systemImage: "calendar"
                )
                if received > 0 {
                    Text("·")
                    Text("\(Money.formatted(minor: shownTotal.amountMinor, currency: shownTotal.currency)) total")
                }
                Spacer()
                statusBadge(outstanding > 0)
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if let note = receivable.note, !note.isEmpty {
                Text(note)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            if outstanding > 0, receivable.ownerId == environment.currentMemberID {
                Button("Got my coins") {
                    paymentTarget = receivable
                }
                .font(.footnote)
                .buttonStyle(.bordered)
                .padding(.top, 2)
            }
        }
        .padding(.vertical, 4)
        .swipeActions(edge: .trailing) {
            if receivable.ownerId == environment.currentMemberID {
                Button(role: .destructive) {
                    delete(receivable)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    private func statusBadge(_ isOutstanding: Bool) -> some View {
        Text(isOutstanding ? "Outstanding" : "Settled")
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background((isOutstanding ? Color.orange : Color.green).opacity(0.15), in: Capsule())
            .foregroundStyle(isOutstanding ? .orange : .green)
    }

    private func delete(_ receivable: Receivable) {
        Task {
            do {
                try await environment.deleteReceivable(id: receivable.id)
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }
}

private struct AddReceivableView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var amountText = ""
    @State private var date = Date()
    @State private var note = ""
    @State private var accountID = ""
    @State private var errorMessage = ""
    @State private var showError = false
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Who owes you / what for", text: $name)
                    AmountField(
                        title: "Amount (\(environment.baseCurrency.rawValue))",
                        text: $amountText
                    )
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Note (optional)", text: $note)
                    Picker("Money left account", selection: $accountID) {
                        Text("Not linked").tag("")
                        ForEach(environment.accounts) { account in
                            Text("\(account.name) (\(account.currency.rawValue))").tag(account.id)
                        }
                    }
                } header: {
                    Text("Money owed to you")
                } footer: {
                    Text("Track money you lent out or fronted and expect to get back. If you link an account, the amount is deducted from its balance right away (without counting as spending). Leave it not linked if you already recorded the outgoing expense.")
                }
            }
            .themedScreen()
            .navigationTitle(Theme.copy("New Comeback Cash", "New Receivable"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.isEmpty || amountText.isEmpty || isSaving)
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
        isSaving = true
        Task {
            do {
                try await environment.addReceivable(
                    name: name,
                    amountMinor: Money.minorUnits(decimal),
                    date: date,
                    note: note,
                    accountId: accountID.isEmpty ? nil : accountID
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

private struct RecordReceiptView: View {
    let receivable: Receivable
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var amountText = ""
    @State private var date = Date()
    @State private var note = ""
    @State private var accountID = ""
    @State private var errorMessage = ""
    @State private var showError = false
    @State private var isSaving = false

    private var outstandingMinor: Int {
        environment.receivableOutstandingMinor(receivable)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent(
                        "Outstanding",
                        value: environment.formattedFromBase(minor: outstandingMinor)
                    )
                    AmountField(
                        title: "Amount received (\(environment.baseCurrency.rawValue))",
                        text: $amountText
                    )
                    DatePicker("Date", selection: $date, in: ...Date(), displayedComponents: .date)
                    TextField("Note (optional)", text: $note)
                    Picker("Deposit to account", selection: $accountID) {
                        ForEach(environment.accounts) { account in
                            Text("\(account.name) (\(account.currency.rawValue))").tag(account.id)
                        }
                    }
                } footer: {
                    Text("The amount is added to the selected account's balance right away. It doesn't count as income or spending. When the full amount is returned, the receivable is marked settled.")
                }
            }
            .themedScreen()
            .navigationTitle(Theme.copy("Coins Are Back", "Money In"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(amountText.isEmpty || accountID.isEmpty || isSaving)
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
        isSaving = true
        Task {
            do {
                try await environment.recordReceivablePayment(
                    receivableId: receivable.id,
                    amountMinor: Money.minorUnits(decimal),
                    date: date,
                    note: note,
                    accountId: accountID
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
