import SwiftUI

struct TransactionsView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var editingTransaction: Transaction?
    @State private var pendingDelete: Transaction?
    @State private var errorMessage = ""
    @State private var showError = false

    var body: some View {
        @Bindable var environment = environment
        NavigationStack {
            List {
                Section {
                    ProfileSwitch(scope: $environment.profileScope)
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                }

                if environment.scopedTransactions.isEmpty {
                    ContentUnavailableView(
                        Theme.copy("No money moves yet", "No moves yet"),
                        systemImage: "list.bullet.rectangle",
                        description: Text(Theme.copy("Log your first money move from Home", "Log your first move from The Block."))
                    )
                    .listRowBackground(Color.clear)
                } else {
                    Section(Theme.copy("Money moves", "Moves")) {
                        ForEach(environment.scopedTransactions) { transaction in
                            TransactionRow(
                                transaction: transaction,
                                accountName: environment.account(for: transaction.accountId)?.name ?? "Account",
                                categoryName: environment.categoryDisplayName(for: transaction.categoryId),
                                currency: environment.account(for: transaction.accountId)?.currency ?? environment.baseCurrency
                            )
                            .swipeActions(edge: .trailing) {
                                if environment.account(for: transaction.accountId)?.ownerId == environment.currentMemberID {
                                    Button(role: .destructive) {
                                        pendingDelete = transaction
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }

                                if transaction.ownerId == environment.currentMemberID {
                                    Button {
                                        editingTransaction = transaction
                                    } label: {
                                        Label("Edit", systemImage: "pencil")
                                    }
                                    .tint(Theme.primary)
                                }
                            }
                        }
                    }
                }

                if !environment.scopedTransfers.isEmpty {
                    Section(Theme.copy("Shuffles", "Transfers")) {
                        ForEach(environment.scopedTransfers) { transfer in
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Transfer")
                                    .font(.subheadline.weight(.medium))
                                Text("\(environment.account(for: transfer.sourceAccountId)?.name ?? "Account") → \(environment.account(for: transfer.destinationAccountId)?.name ?? "Account")")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(transfer.date, style: .date)
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
            }
            .themedScreen()
            .navigationTitle(Theme.copy("Receipts", "Moves"))
        }
        .sheet(item: $editingTransaction) { transaction in
            QuickEntryView(editing: transaction)
        }
        .confirmationDialog(
            "Delete this transaction?",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let transaction = pendingDelete {
                    delete(transaction)
                }
                pendingDelete = nil
            }
            Button("Cancel", role: .cancel) {
                pendingDelete = nil
            }
        }
        .alert("Couldn't delete", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }

    private func delete(_ transaction: Transaction) {
        Task {
            do {
                try await environment.deleteTransaction(id: transaction.id)
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }
}
