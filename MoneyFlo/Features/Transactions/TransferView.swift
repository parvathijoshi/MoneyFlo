import SwiftUI

struct TransferView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var sourceAccountID = ""
    @State private var destinationAccountID = ""
    @State private var amountText = ""
    @State private var date = Date()
    @State private var note = ""
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var isSaving = false

    private var canSave: Bool {
        !sourceAccountID.isEmpty
            && !destinationAccountID.isEmpty
            && sourceAccountID != destinationAccountID
            && !amountText.isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("From") {
                    Picker("Source account", selection: $sourceAccountID) {
                        Text("Select an account").tag("")
                        ForEach(environment.accounts) { account in
                            Text("\(account.name) (\(account.currency.rawValue))").tag(account.id)
                        }
                    }
                }

                Section("To") {
                    Picker("Destination account", selection: $destinationAccountID) {
                        Text("Select an account").tag("")
                        ForEach(environment.accounts) { account in
                            Text("\(account.name) (\(account.currency.rawValue))").tag(account.id)
                        }
                    }
                }

                Section("Transfer details") {
                    AmountField(title: "Amount", text: $amountText)
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Note (optional)", text: $note)
                }

                if let source = environment.account(for: sourceAccountID),
                   let destination = environment.account(for: destinationAccountID),
                   source.currency != destination.currency {
                    Section {
                        Text("This transfer converts \(source.currency.rawValue) to \(destination.currency.rawValue). The current rate is applied and locked when you save.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } header: {
                        Text("Currency conversion")
                    }
                }
            }
            .themedScreen()
            .navigationTitle(Theme.copy("Shuffle Money", "Move Money"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!canSave || isSaving)
                }
            }
            .onAppear {
                if sourceAccountID.isEmpty { sourceAccountID = environment.accounts.first?.id ?? "" }
                if destinationAccountID.isEmpty {
                    destinationAccountID = environment.accounts.dropFirst().first?.id ?? ""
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
                try await environment.addTransfer(
                    sourceAccountId: sourceAccountID,
                    destinationAccountId: destinationAccountID,
                    amountMinor: Money.minorUnits(decimal),
                    date: date,
                    note: note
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
