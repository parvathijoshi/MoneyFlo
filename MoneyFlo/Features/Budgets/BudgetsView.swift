import SwiftUI

struct BudgetsView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var showAddBudget = false

    private var ownerIDs: [String] {
        environment.scopeOwnerIDs
    }

    private var personalProgress: [BudgetProgress] {
        environment.personalBudgetProgress(ownerIDs: ownerIDs, month: environment.currentMonthKey)
    }

    private var householdProgress: [HouseholdBudgetProgress] {
        environment.householdBudgetProgress(month: environment.currentMonthKey)
    }

    var body: some View {
        @Bindable var environment = environment
        NavigationStack {
            List {
                Section {
                    ProfileSwitch(scope: $environment.profileScope)
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                }

                if environment.profileScope == .household {
                    householdSection
                } else {
                    personalSection
                }
            }
            .themedScreen()
            .navigationTitle(Theme.copy("Coin Control", "Budget Control"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddBudget = true
                    } label: {
                        Label("New limit", systemImage: "plus")
                    }
                    .disabled(environment.profileScope == .household)
                }
            }
            .sheet(isPresented: $showAddBudget) {
                AddBudgetView()
            }
        }
    }

    @ViewBuilder
    private var personalSection: some View {
        if personalProgress.isEmpty {
            Section {
                ContentUnavailableView(
                    Theme.copy("No coin rules yet, free spirit", "No rules yet. Set the line."),
                    systemImage: "chart.pie",
                    description: Text(Theme.copy("Set a monthly limit to keep your coins in check", "Set a monthly limit and keep spending in check."))
                )
            }
        } else {
            Section(Theme.copy("My coin rules", "My rules")) {
                ForEach(personalProgress) { progress in
                    BudgetCard(progress: progress)
                }
            }
        }
    }

    @ViewBuilder
    private var householdSection: some View {
        if householdProgress.isEmpty {
            Section {
                ContentUnavailableView(
                    Theme.copy("No shared coin rules yet", "No shared rules yet"),
                    systemImage: "person.2",
                    description: Text(Theme.copy("Both of you need at least one coin rule this month", "Both of you need at least one rule this month."))
                )
            }
        } else {
            Section(Theme.copy("Our shared coin rules", "Our shared rules")) {
                ForEach(householdProgress) { progress in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 10) {
                            CategoryIconTile(
                                emoji: CategoryEmoji.emoji(forName: progress.categoryName),
                                size: 30
                            )
                            Text(CategoryVibes.name(forName: progress.categoryName))
                                .font(.headline)
                            Spacer()
                            Text("\(Int(progress.percentUsed * 100))%")
                                .font(.caption)
                                .foregroundStyle(progress.isOverBudget ? Theme.expense : .secondary)
                        }
                        CuteProgressBar(
                            progress: progress.percentUsed,
                            tint: progress.isOverBudget ? Theme.expense : Theme.primary
                        )
                        HStack {
                            Text("Spent \(environment.formattedFromBase(minor: progress.spentMinor))")
                            Spacer()
                            Text("Limit \(environment.formattedFromBase(minor: progress.limitMinor))")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }
}

private struct BudgetCard: View {
    let progress: BudgetProgress
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                let emoji = progress.category.map(CategoryEmoji.emoji(for:)) ?? "🏷️"
                let name = progress.category.map(CategoryVibes.name(for:)) ?? "Category"
                CategoryIconTile(emoji: emoji, size: 30)
                Text(name)
                    .font(.headline)
                Spacer()
                Text("\(Int(progress.percentUsed * 100))%")
                    .font(.caption)
                    .foregroundStyle(progress.isOverBudget ? Theme.expense : .secondary)
            }
            CuteProgressBar(
                progress: progress.percentUsed,
                tint: progress.isOverBudget ? Theme.expense : Theme.primary
            )
            HStack {
                Text("Spent \(environment.formattedFromBase(minor: progress.spentMinor))")
                Spacer()
                if progress.isOverBudget {
                    Text("Over by \(environment.formattedFromBase(minor: progress.overspendMinor))")
                        .foregroundStyle(.red)
                } else {
                    Text("Left \(environment.formattedFromBase(minor: progress.remainingMinor))")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

private struct AddBudgetView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var categoryID = ""
    @State private var limitText = ""
    @State private var showError = false
    @State private var errorMessage = ""

    private var expenseCategories: [Category] {
        environment.categories.filter { $0.type == .expense && $0.active }
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Category", selection: $categoryID) {
                    Text("Select a category").tag("")
                    ForEach(expenseCategories) { category in
                        Text("\(CategoryEmoji.emoji(for: category)) \(CategoryVibes.name(for: category))").tag(category.id)
                    }
                }
                AmountField(title: "Monthly limit", text: $limitText)
                Text("Budget for \(environment.currentMonthKey), entered in the household base currency (\(environment.baseCurrency.rawValue)).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .themedScreen()
            .navigationTitle(Theme.copy("New Coin Rule", "New Rule"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(categoryID.isEmpty || limitText.isEmpty)
                }
            }
            .onAppear {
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
        guard let decimal = Decimal(string: limitText, locale: Locale(identifier: "en_US_POSIX")) else {
            errorMessage = LedgerError.budgetLimitMustBePositive.localizedDescription
            showError = true
            return
        }
        Task {
            do {
                try await environment.addBudget(
                    categoryId: categoryID,
                    limitMinor: Money.minorUnits(decimal),
                    month: environment.currentMonthKey
                )
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }
}
