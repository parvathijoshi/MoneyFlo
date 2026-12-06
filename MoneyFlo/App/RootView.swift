import Foundation
import SwiftUI

private enum AppTab: String, Hashable {
    case dashboard
    case transactions
    case budgets
    case netWorth
    case more
}

private struct QAScreen: Identifiable {
    let id: String
}

struct RootView: View {
    @Environment(AppEnvironment.self) private var environment
    @SceneStorage("moneyflo.selectedTab") private var selectedTab: AppTab = RootView.initialTab
    @State private var qaScreen: QAScreen? = ProcessInfo.processInfo
        .environment["MONEYFLO_OPEN_SCREEN"]
        .map(QAScreen.init)

    /// Development hook: `SIMCTL_CHILD_MONEYFLO_INITIAL_TAB=netWorth`
    /// launches the app directly on a tab (used for QA screenshots).
    private static var initialTab: AppTab {
        switch ProcessInfo.processInfo.environment["MONEYFLO_INITIAL_TAB"] {
        case "transactions": return .transactions
        case "budgets": return .budgets
        case "netWorth", "networth": return .netWorth
        case "more": return .more
        default: return .dashboard
        }
    }

    var body: some View {
        ZStack {
            ThemeBackgroundArt()
            if let session = environment.session {
                switch session.phase {
                case .restoring:
                    ProgressView("Connecting…")
                        .controlSize(.large)
                        .tint(Theme.primary)
                case .signedOut, .needsHousehold:
                    AuthFlowView(session: session)
                case .ready:
                    mainTabs
                }
            } else {
                mainTabs
            }
        }
        .id(environment.themeID)
        .preferredColorScheme(environment.themeID.isDark ? .dark : .light)
    }

    private var mainTabs: some View {
        TabView(selection: $selectedTab) {
            DashboardView()
                .tabItem { Label(Theme.copy("Home", "The Block"), systemImage: "house") }
                .tag(AppTab.dashboard)

            TransactionsView()
                .tabItem { Label(Theme.copy("Receipts", "Moves"), systemImage: "list.bullet.rectangle") }
                .tag(AppTab.transactions)

            BudgetsView()
                .tabItem { Label("Budgets", systemImage: "chart.pie") }
                .tag(AppTab.budgets)

            NetWorthView()
                .tabItem { Label(Theme.copy("Glow-Up", "The Empire"), systemImage: "chart.line.uptrend.xyaxis") }
                .tag(AppTab.netWorth)

            MoreView()
                .tabItem { Label("More", systemImage: "ellipsis.circle") }
                .badge(environment.attentionBills.count)
                .tag(AppTab.more)
        }
        .tint(Theme.primary)
        .sheet(item: $qaScreen) { screen in
            qaScreenView(screen.id)
        }
        .onAppear {
            if let raw = ProcessInfo.processInfo.environment["MONEYFLO_INITIAL_TAB"] {
                switch raw {
                case "transactions": selectedTab = .transactions
                case "budgets": selectedTab = .budgets
                case "netWorth", "networth": selectedTab = .netWorth
                case "more": selectedTab = .more
                default: selectedTab = .dashboard
                }
            }
        }
    }

    /// QA hook: launch with MONEYFLO_OPEN_SCREEN=<name> to present a screen
    /// directly for screenshots.
    @ViewBuilder
    private func qaScreenView(_ id: String) -> some View {
        switch id {
        case "bills":
            NavigationStack { BillsView() }
        case "receivables":
            NavigationStack { ReceivablesView() }
        case "loans":
            NavigationStack { LoansView() }
        case "goals":
            GoalsView()
        case "chat":
            MoneyChatView()
        case "summary":
            SummariesView()
        case "accounts":
            NavigationStack { AccountsView() }
        case "categories":
            NavigationStack { CategoryManagementView() }
        case "settings":
            NavigationStack { SettingsView() }
        default:
            EmptyView()
        }
    }
}
