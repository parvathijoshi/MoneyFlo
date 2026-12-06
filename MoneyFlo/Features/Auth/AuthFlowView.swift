import SwiftUI

struct AuthFlowView: View {
    @Bindable var session: LedgerSession

    var body: some View {
        switch session.phase {
        case .restoring:
            ProgressView("Connecting…")
        case .signedOut:
            SignInView(session: session)
        case .needsHousehold:
            HouseholdSetupView(session: session)
        case .ready:
            ProgressView()
        }
    }
}

private struct SignInView: View {
    @Bindable var session: LedgerSession
    @State private var email = ""
    @State private var password = ""
    @State private var isSignUp = false
    @State private var errorMessage: String?
    @State private var isBusy = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Email", text: $email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .autocorrectionDisabled()
                    SecureField("Password", text: $password)
                } header: {
                    Text("MoneyFlo household")
                } footer: {
                    Text("Each partner signs in with their own account, then joins the same household.")
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button(isSignUp ? "Create account" : "Sign in") {
                        submit()
                    }
                    .disabled(email.isEmpty || password.isEmpty || isBusy)

                    Button(isSignUp ? "I already have an account" : "Create a new account") {
                        isSignUp.toggle()
                        errorMessage = nil
                    }
                    .font(.footnote)
                }
            }
            .themedScreen()
            .navigationTitle("MoneyFlo")
            .overlay {
                if isBusy { ProgressView() }
            }
        }
    }

    private func submit() {
        isBusy = true
        errorMessage = nil
        Task {
            do {
                if isSignUp {
                    try await session.signUp(email: email, password: password)
                } else {
                    try await session.signIn(email: email, password: password)
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            isBusy = false
        }
    }
}

private struct HouseholdSetupView: View {
    @Bindable var session: LedgerSession
    @Environment(AppEnvironment.self) private var environment
    @State private var mode = Mode.create
    @State private var displayName = ""
    @State private var baseCurrency: CurrencyCode = .CAD
    @State private var displayCurrency: CurrencyCode = .CAD
    @State private var displayCurrencyChosen = false
    @State private var theme: ThemeID = .blush
    @State private var householdID = ""
    @State private var inviteCode = ""
    @State private var errorMessage: String?
    @State private var isBusy = false

    private enum Mode: String, CaseIterable, Identifiable {
        case create = "Create"
        case join = "Join"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Your profile") {
                    TextField("Display name", text: $displayName)
                    Picker("Your display currency", selection: displayCurrencySelection) {
                        ForEach(CurrencyCode.allCases) { currency in
                            Text("\(currency.rawValue) · \(currency.displayName)").tag(currency)
                        }
                    }
                }

                Section {
                    ThemePicker(selection: theme) { theme = $0 }
                } header: {
                    Text("Your look")
                } footer: {
                    Text("You can change this any time in Settings.")
                }

                Section {
                    Picker("Household", selection: $mode) {
                        ForEach(Mode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                if mode == .create {
                    Section {
                        Picker("Base currency", selection: $baseCurrency) {
                            ForEach(CurrencyCode.allCases) { currency in
                                Text("\(currency.rawValue) · \(currency.displayName)").tag(currency)
                            }
                        }
                    } footer: {
                        Text("The base currency stores all shared amounts. It is shared by both members and cannot change after the first account activity. Your display currency only changes how amounts appear on your phone.")
                    }
                    .onChange(of: baseCurrency) { _, newValue in
                        if !displayCurrencyChosen {
                            displayCurrency = newValue
                        }
                    }
                } else {
                    Section {
                        TextField("Household ID", text: $householdID)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField("Invite code", text: $inviteCode)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                    } header: {
                        Text("Join your partner's household")
                    } footer: {
                        Text("Ask your partner for the household ID and invite code from their MoneyFlo Settings. Your display currency only changes how amounts appear on your phone.")
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button(mode == .create ? "Create household" : "Join household") {
                        submit()
                    }
                    .disabled(displayName.isEmpty || isBusy || (mode == .join && (householdID.isEmpty || inviteCode.isEmpty)))
                }

                Section {
                    Button("Sign out", role: .destructive) {
                        session.signOut()
                    }
                }
            }
            .themedScreen()
            .navigationTitle(mode == .create ? "Create Household" : "Join Household")
            .overlay {
                if isBusy { ProgressView() }
            }
        }
    }

    private var displayCurrencySelection: Binding<CurrencyCode> {
        Binding(
            get: { displayCurrency },
            set: { newValue in
                displayCurrency = newValue
                displayCurrencyChosen = true
            }
        )
    }

    private func submit() {
        isBusy = true
        errorMessage = nil
        Task {
            do {
                if mode == .create {
                    try await session.createHousehold(
                        displayName: displayName,
                        baseCurrency: baseCurrency,
                        displayCurrency: displayCurrency
                    )
                } else {
                    try await session.joinHousehold(
                        displayName: displayName,
                        householdID: householdID,
                        code: inviteCode,
                        displayCurrency: displayCurrency
                    )
                }
                environment.setTheme(theme)
            } catch {
                errorMessage = error.localizedDescription
            }
            isBusy = false
        }
    }
}
