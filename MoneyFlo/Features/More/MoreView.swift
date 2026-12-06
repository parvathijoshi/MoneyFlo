import SwiftUI

struct MoreView: View {
    @State private var showChat = false

    var body: some View {
        NavigationStack {
            List {
                Section(Theme.copy("Insights", "Insights")) {
                    NavigationLink {
                        SummariesView()
                    } label: {
                        Label(Theme.copy("Money Tea", "The Playbook"), systemImage: "chart.bar")
                    }
                    Button {
                        showChat = true
                    } label: {
                        Label(
                            Theme.copy("Money Chat", "The Wire"),
                            systemImage: "bubble.left.and.bubble.right"
                        )
                    }
                }

                Section(Theme.copy("Plan", "Plan")) {
                    NavigationLink {
                        BillsView()
                    } label: {
                        Label(Theme.copy("Adulting Fees", "Bills"), systemImage: "calendar.badge.clock")
                    }
                    NavigationLink {
                        ReceivablesView()
                    } label: {
                        Label(Theme.copy("Comeback Cash", "Collections"), systemImage: "arrow.down.left.circle")
                    }
                    NavigationLink {
                        LoansView()
                    } label: {
                        Label(Theme.copy("Damage Control", "Damage Report"), systemImage: "creditcard")
                    }
                    NavigationLink {
                        GoalsView()
                    } label: {
                        Label(Theme.copy("Dream Funds", "Stack Season"), systemImage: "target")
                    }
                }

                Section(Theme.copy("Household", "Household")) {
                    NavigationLink {
                        AccountsView()
                    } label: {
                        Label(Theme.copy("Money Pots", "Stashes"), systemImage: "building.columns")
                    }
                    NavigationLink {
                        CategoryManagementView()
                    } label: {
                        Label(Theme.copy("Money Vibes", "Categories"), systemImage: "tag")
                    }
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Label(Theme.copy("Vibe Settings", "The Crib"), systemImage: "gearshape")
                    }
                }
            }
            .themedScreen()
            .navigationTitle("More")
        }
        .sheet(isPresented: $showChat) {
            MoneyChatView()
        }
    }
}
