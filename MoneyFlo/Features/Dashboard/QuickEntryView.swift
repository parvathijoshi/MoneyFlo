import SwiftUI

struct QuickEntryView: View {
    let editing: Transaction?

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    init(editing: Transaction? = nil) {
        self.editing = editing
    }

    @State private var type: EntryType = .expense
    @State private var amountText = ""
    @State private var entryDescription = ""
    @State private var note = ""
    @State private var date = Date()
    @State private var selectedAccountID = ""
    @State private var selectedCategoryID = ""
    @State private var isSaving = false
    @State private var showError = false
    @State private var errorMessage = ""

    private var availableCategories: [Category] {
        environment.categories.filter { $0.type == type && $0.active }
    }

    private var canSave: Bool {
        !amountText.isEmpty && !selectedAccountID.isEmpty && !selectedCategoryID.isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $type) {
                        ForEach(EntryType.allCases) { entryType in
                            Text(entryType.displayName).tag(entryType)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Details") {
                    AmountField(title: "Amount", text: $amountText)
                    TextField("Description", text: $entryDescription)
                    DatePicker("Date", selection: $date, displayedComponents: .date)

                    Picker("Account", selection: $selectedAccountID) {
                        Text("Select an account").tag("")
                        ForEach(environment.accounts) { account in
                            Text("\(account.name) (\(account.currency.rawValue))").tag(account.id)
                        }
                    }

                    Picker("Category", selection: $selectedCategoryID) {
                        Text("Select a category").tag("")
                        ForEach(availableCategories) { category in
                            Text("\(CategoryEmoji.emoji(for: category)) \(CategoryVibes.name(for: category))").tag(category.id)
                        }
                    }
                }

                Section("Note (optional)") {
                    TextField("Add a note", text: $note, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .themedScreen()
            .navigationTitle(editing == nil ? Theme.copy("New Money Move", "New Move") : Theme.copy("Edit Money Move", "Edit Move"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!canSave || isSaving)
                }
            }
            .onAppear(perform: applyInitialValues)
            .onChange(of: type) { _, _ in
                if !availableCategories.contains(where: { $0.id == selectedCategoryID }) {
                    selectedCategoryID = availableCategories.first?.id ?? ""
                }
            }
            .alert("Couldn't save", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private func applyInitialValues() {
        if let editing {
            type = editing.type
            amountText = NSDecimalNumber(decimal: Money.decimal(minor: editing.amountMinor)).stringValue
            entryDescription = editing.description
            note = editing.note ?? ""
            date = editing.date
            selectedAccountID = editing.accountId
            selectedCategoryID = editing.categoryId
        }
        if selectedAccountID.isEmpty {
            selectedAccountID = environment.accounts.first?.id ?? ""
        }
        if selectedCategoryID.isEmpty {
            selectedCategoryID = availableCategories.first?.id ?? ""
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
                if let editing {
                    try await environment.updateTransaction(
                        id: editing.id,
                        type: type,
                        amountMinor: Money.minorUnits(decimal),
                        date: date,
                        accountId: selectedAccountID,
                        categoryId: selectedCategoryID,
                        description: entryDescription,
                        note: note
                    )
                } else {
                    try await environment.addTransaction(
                        type: type,
                        amountMinor: Money.minorUnits(decimal),
                        date: date,
                        accountId: selectedAccountID,
                        categoryId: selectedCategoryID,
                        description: entryDescription,
                        note: note
                    )
                }
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
            isSaving = false
        }
    }
}
