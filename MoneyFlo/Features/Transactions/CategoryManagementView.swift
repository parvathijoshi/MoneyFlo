import SwiftUI

struct CategoryManagementView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var showAdd = false
    @State private var errorMessage = ""
    @State private var showError = false

    private var expenseCategories: [Category] {
        environment.categories.filter { $0.type == .expense }.sorted { $0.name < $1.name }
    }

    private var incomeCategories: [Category] {
        environment.categories.filter { $0.type == .income }.sorted { $0.name < $1.name }
    }

    var body: some View {
        List {
            section(title: "Expense categories", categories: expenseCategories)
            section(title: "Income categories", categories: incomeCategories)
        }
        .themedScreen()
        .navigationTitle(Theme.copy("Money Vibes", "Categories"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAdd = true
                } label: {
                    Label("Add category", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            AddCategoryView()
        }
        .alert("Couldn't delete", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }

    private func section(title: String, categories: [Category]) -> some View {
        Section(title) {
            ForEach(categories) { category in
                HStack(spacing: 10) {
                    EmojiBadge(
                        emoji: CategoryEmoji.emoji(for: category),
                        fill: category.type == .income ? Theme.accentMint : Theme.primaryPale,
                        size: 32
                    )
                    Text(CategoryVibes.name(for: category))
                    Spacer()
                    if !category.isDefault {
                        Text(environment.memberName(for: category.ownerId ?? ""))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .swipeActions {
                    if !category.isDefault && category.ownerId == environment.currentMemberID {
                        Button(role: .destructive) {
                            delete(category)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    private func delete(_ category: Category) {
        Task {
            do {
                try await environment.deleteCategory(id: category.id)
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }
}

private struct AddCategoryView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var type: EntryType = .expense
    @State private var emoji = Theme.isNeon ? "🏷️" : "🎀"
    @State private var errorMessage = ""
    @State private var showError = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Category details") {
                    HStack(spacing: 10) {
                        Text(emoji)
                            .font(.system(size: 26))
                            .frame(width: 44, height: 44)
                            .background(Theme.primaryPale, in: Circle())
                        TextField("Category name", text: $name)
                    }
                    Picker("Type", selection: $type) {
                        ForEach(EntryType.allCases) { entryType in
                            Text(entryType.displayName).tag(entryType)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    EmojiPicker(selection: $emoji)
                } header: {
                    Text(Theme.copy("Choose an emoji", "Choose an emoji"))
                } footer: {
                    Text("This emoji shows next to the category in budgets, summaries, and transactions.")
                }
            }
            .themedScreen()
            .navigationTitle(Theme.copy("New Money Vibe", "New Category"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.isEmpty)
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
        Task {
            do {
                try await environment.addCategory(name: name, type: type, emoji: emoji)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }
}
