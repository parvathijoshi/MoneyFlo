import SwiftUI

struct SettingsView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var inviteEmail = ""
    @State private var inviteMessage: String?
    @State private var inviteError: String?

    private var displayCurrencySelection: Binding<CurrencyCode> {
        Binding(
            get: { environment.displayCurrency },
            set: { environment.updateDisplayCurrency($0) }
        )
    }

    var body: some View {
        @Bindable var environment = environment
        Form {
            Section {
                ThemePicker(selection: environment.themeID) { theme in
                    environment.setTheme(theme)
                }
            } header: {
                Text(Theme.copy("Your vibe", "Your look"))
            } footer: {
                Text(
                    Theme.copy(
                        "This changes how MoneyFlo looks and talks on this phone. Your partner keeps their own look.",
                        "This changes the block's look and language on this phone. Your partner runs their own style."
                    )
                )
            }

            Section(Theme.copy("Viewing as", "Viewing as")) {
                ProfileSwitch(scope: $environment.profileScope)
            }

            Section(Theme.copy("Our household", "The household")) {
                LabeledContent("You", value: environment.currentMember?.displayName ?? "Unknown")
                LabeledContent("Partner", value: environment.partner?.displayName ?? "Unknown")
                LabeledContent("Members", value: "\(environment.household.memberUids.count) of 2")
            }

            Section {
                LabeledContent("Household base", value: environment.baseCurrency.rawValue)
                Picker("Your display currency", selection: displayCurrencySelection) {
                    ForEach(CurrencyCode.allCases) { currency in
                        Text("\(currency.rawValue) · \(currency.displayName)").tag(currency)
                    }
                }
                if let partner = environment.partner {
                    LabeledContent(
                        "Partner's display",
                        value: (partner.displayCurrency ?? environment.baseCurrency).rawValue
                    )
                }
            } header: {
                Text(Theme.copy("Our money", "The money"))
            } footer: {
                Text("Shared amounts are stored in the household base currency and converted to your display currency using the latest exchange rates. Changing this only affects what you see on your phone.")
            }

            if let session = environment.session {
                Section {
                    HStack {
                        Text("Household ID")
                        Spacer()
                        Text(session.householdID ?? "—")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .accessibilityIdentifier("householdIDValue")
                    }
                    TextField("Partner's email", text: $inviteEmail)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .autocorrectionDisabled()
                    Button("Create invite code") {
                        createInvite(session: session)
                    }
                    .disabled(inviteEmail.isEmpty)
                    if let inviteMessage {
                        Text(inviteMessage)
                            .font(.footnote)
                            .textSelection(.enabled)
                            .accessibilityIdentifier("inviteCodeValue")
                    }
                    if let inviteError {
                        Text(inviteError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                } header: {
                    Text("Invite your partner")
                } footer: {
                    Text("Share the household ID and the one-time code. The code only works for the email you enter and expires after the second member joins.")
                }
            }

            Section(Theme.copy("Gentle reminders", "Reminders")) {
                Toggle(
                    "Budget-exceeded reminders",
                    isOn: Binding(
                        get: { environment.currentMember?.remindersEnabled ?? false },
                        set: { environment.toggleReminders($0) }
                    )
                )
                Text("Reminders appear on this phone when your budget is exceeded. The in-app over-budget state is always shown.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section(Theme.copy("Sync vibes", "Sync status")) {
                LabeledContent("Status", value: environment.syncState.label)
                if environment.isFirebaseConfigured {
                    Text("Firebase is configured. Shared sync wiring is the next implementation step.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Local preview mode. Add GoogleService-Info.plist and the Firebase data layer to enable two-phone sync.")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            }

            if let session = environment.session {
                Section(Theme.copy("Account", "Account")) {
                    LabeledContent("Signed in as", value: session.authService.email ?? "Unknown")
                    Button("Sign out", role: .destructive) {
                        session.signOut()
                    }
                }
            }

            Section(Theme.copy("About MoneyFlo", "About MoneyFlo")) {
                LabeledContent("App", value: "MoneyFlo")
                LabeledContent("Version", value: "0.1.0 (preview)")
                Text("Photography via Unsplash: Rana H and zaky jundana.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .themedScreen()
        .navigationTitle(Theme.copy("Vibe Settings", "The Crib"))
    }

    private func createInvite(session: LedgerSession) {
        inviteMessage = nil
        inviteError = nil
        Task {
            do {
                let invite = try await session.createInvite(email: inviteEmail)
                inviteMessage = "Invite code: \(invite.code)"
                inviteEmail = ""
            } catch {
                inviteError = error.localizedDescription
            }
        }
    }
}
