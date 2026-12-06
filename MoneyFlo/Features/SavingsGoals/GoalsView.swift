import SwiftUI

struct GoalsView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var showAddGoal = false
    @State private var contributionGoal: SavingsGoal?

    private var scopedGoals: [SavingsGoal] {
        let owners = Set(environment.scopeOwnerIDs)
        return environment.goals.filter { owners.contains($0.ownerId) }
    }

    var body: some View {
        @Bindable var environment = environment
        List {
            Section {
                ProfileSwitch(scope: $environment.profileScope)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
            }

            if scopedGoals.isEmpty {
                ContentUnavailableView(
                    Theme.copy("No dream funds yet", "No stacks yet"),
                    systemImage: "target",
                    description: Text(Theme.copy("Start saving for something that makes you smile", "Pick something worth chasing."))
                )
                .listRowBackground(Color.clear)
            } else {
                Section("Goals") {
                    ForEach(scopedGoals) { goal in
                        goalRow(goal)
                    }
                }
            }
        }
        .themedScreen()
        .navigationTitle(Theme.copy("Dream Funds", "Stack Season"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAddGoal = true
                } label: {
                    Label(Theme.copy("New dream fund", "New stack"), systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddGoal) {
            AddGoalView()
        }
        .sheet(item: $contributionGoal) { goal in
            AddContributionView(goal: goal)
        }
    }

    private func goalRow(_ goal: SavingsGoal) -> some View {
        let contributed = environment.contributedMinor(for: goal)
        let progress = environment.goalProgress(for: goal)
        let status = environment.effectiveGoalStatus(for: goal)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                EmojiBadge(emoji: GoalEmoji.emoji(for: goal), fill: Theme.accentPink, size: 34)
                Text(goal.name).font(.headline)
                Spacer()
                Text(statusLabel(status))
                    .font(.caption)
                    .foregroundStyle(status == .overdue ? Theme.expense : .secondary)
            }
            CuteProgressBar(progress: progress, tint: Theme.primary)
            HStack {
                Text("Saved \(environment.formattedFromBase(minor: contributed))")
                Spacer()
                Text("of \(environment.formattedFromBase(minor: goal.targetMinor))")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            Text("Owner: \(environment.memberName(for: goal.ownerId))")
                .font(.caption2)
                .foregroundStyle(.tertiary)

            if goal.ownerId == environment.currentMemberID && status != .completed {
                Button(Theme.copy("Top up", "Add to the stack")) {
                    contributionGoal = goal
                }
                .font(.footnote)
                .buttonStyle(.bordered)
                .padding(.top, 2)
            }
        }
        .padding(.vertical, 4)
    }

    private func statusLabel(_ status: GoalStatus) -> String {
        switch status {
        case .active: return "Active"
        case .achieved: return "Achieved"
        case .overdue: return "Overdue"
        case .completed: return "Completed"
        }
    }
}

private struct AddGoalView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var emoji = "🎯"
    @State private var targetText = ""
    @State private var hasTargetDate = false
    @State private var targetDate = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()
    @State private var showError = false
    @State private var errorMessage = ""

    var body: some View {
        NavigationStack {
            Form {
                Section(Theme.copy("Your dream goal", "The goal")) {
                    HStack(spacing: 10) {
                        Text(emoji)
                            .font(.system(size: 26))
                            .frame(width: 44, height: 44)
                            .background(Theme.accentPink, in: Circle())
                        TextField("Goal name", text: $name)
                    }
                    AmountField(title: "Target amount", text: $targetText)
                    Text("Entered in the household base currency (\(environment.baseCurrency.rawValue)).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Toggle("Has target date", isOn: $hasTargetDate)
                    if hasTargetDate {
                        DatePicker("Target date", selection: $targetDate, displayedComponents: .date)
                    }
                }

                Section {
                    EmojiPicker(selection: $emoji, choices: GoalEmoji.choices)
                } header: {
                    Text(Theme.copy("Choose an emoji", "Choose an emoji"))
                }
            }
            .themedScreen()
            .navigationTitle(Theme.copy("New Dream Fund", "New Stack"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.isEmpty || targetText.isEmpty)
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
        guard let decimal = Decimal(string: targetText, locale: Locale(identifier: "en_US_POSIX")) else {
            errorMessage = LedgerError.amountMustBePositive.localizedDescription
            showError = true
            return
        }
        Task {
            do {
                try await environment.addGoal(
                    name: name,
                    targetMinor: Money.minorUnits(decimal),
                    targetDate: hasTargetDate ? targetDate : nil,
                    emoji: emoji
                )
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }
}

private struct AddContributionView: View {
    let goal: SavingsGoal
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var amountText = ""
    @State private var date = Date()
    @State private var note = ""
    @State private var showError = false
    @State private var errorMessage = ""

    var body: some View {
        NavigationStack {
            Form {
                Text("Goal: \(GoalEmoji.emoji(for: goal)) \(goal.name)")
                    .font(.headline)
                AmountField(title: "Contribution amount", text: $amountText)
                Text("Entered in the household base currency (\(environment.baseCurrency.rawValue)).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                DatePicker("Date", selection: $date, displayedComponents: .date)
                TextField("Note (optional)", text: $note)
            }
            .themedScreen()
            .navigationTitle(Theme.copy("Top Up the Dream", "Add to the Stack"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(amountText.isEmpty)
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
                try await environment.addContribution(
                    goalId: goal.id,
                    amountMinor: Money.minorUnits(decimal),
                    date: date,
                    note: note
                )
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }
}
