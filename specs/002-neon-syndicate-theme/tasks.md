# Tasks: Neon Syndicate Theme and Account-Linked Loan Payments

**Input**: Design documents from `/specs/002-neon-syndicate-theme/`
**Prerequisites**: [plan.md](./plan.md), [spec.md](./spec.md), [research.md](./research.md), [data-model.md](./data-model.md), [quickstart.md](./quickstart.md)

## Format: `[ID] [P?] Description`

- `[P]` = can run in parallel with other tasks in the same phase.

---

## Phase 1: Theme Foundation

- [x] T001 Create `MoneyFlo/Theme/ThemePalettes.swift` and refactor `Theme.swift`: `ThemeID` (`blush`, `neonSyndicate`), `ThemePalette`, Blush and Neon Syndicate token sets, and a static `Theme` facade backed by `Theme.current`.
- [x] T002 Add `Theme.copy(blush:neon:)` helper and the Neon Syndicate voice vocabulary (dashboard, moves, budgets, summaries, loans, goals, accounts, bills, receivables, net worth, settings, onboarding, alerts).
- [x] T003 Add `MemberProfile.themeID`, per-UID UserDefaults override, `AppEnvironment.themeID`/`setTheme`, launch/apply logic, UIKit chrome reconfiguration, and root rebuild on change.
- [x] T004 Add theme preview cards to the onboarding household setup and Settings; show current selection and apply instantly.

## Phase 2: Visual and Copy Sweep

- [x] T005 Theme the app shell: `RootView`, tab bar, navigation chrome, `ProfileSwitch`, `SyncStatusView`, `BudgetAlertBanner`, `CuteCharts`, `CurrencyText`, `AmountField`.
- [x] T006 Theme and rewrite Dashboard + QuickEntryView copy, including greeting, summary cards, quick actions, goals, pot/stash section, recent moves, empty states.
- [x] T007 Theme and rewrite TransactionsView, TransferView, CategoryManagementView, AccountsView copy, alerts, and empty states.
- [x] T008 Theme and rewrite BudgetsView, SummariesView, LoansView, GoalsView copy, alerts, and empty states.
- [x] T009 Theme and rewrite BillsView, ReceivablesView, NetWorthView, MoreView, SettingsView, AuthFlowView copy.
- [x] T010 Add the MF$ decorative mark and gold currency treatment without replacing true currency codes.
- [x] T011 Mirror the active theme into the widget's App Group and reload timelines on switch; theme the widget views.

## Phase 3: Loan Payment Reconciliation

- [x] T012 Extend `LoanPayment` with `accountAmountMinor`, `accountCurrency`, `lockedRate`, rate metadata, and `adjustmentId`; keep `accountId` optional for legacy payments.
- [x] T013 Refactor `AppEnvironment.logPayment` to lock base→account rate, write the account debit and linked `AccountAdjustment`, and store both amounts.
- [x] T014 Add loan payment editing/deleting that reverses the previous adjustment, relocks when account/date changes, reuses the rate for amount-only edits, and restores both balances.
- [x] T015 Add payment history + edit/delete UI to the loan screen, an account activity/history view showing linked loan payments, and the account-deletion guard.
- [x] T016 Add loan deletion with confirmation that reverses all linked account debits before removing payment history.

## Phase 4: Approved Conflict Fixes

- [x] T017 Honor `MemberProfile.remindersEnabled` in `evaluateBudgetAlerts` (no in-app banner or local notification when disabled) and format reminder figures in the base currency.
- [x] T018 Surface Firestore listener errors and real offline/pending/synced states in `SyncStatusView`/dashboard without blocking saves; add a free-tier limit message.

## Phase 5: Tests and Validation

- [x] T019 [P] Add `MoneyFloTests/ThemePreferenceTests.swift` for fallback, device-override precedence, persistence, and unknown values.
- [x] T020 [P] Add `MoneyFloTests/LoanPaymentReconciliationTests.swift` for same/cross-currency debits, edit, delete, and loan-deletion reversal.
- [ ] T021 Add `MoneyFloUITests/ThemeUITests.swift` for onboarding selection, instant Settings switch, and relaunch persistence.
- [ ] T022 Build, run unit/UI tests, and capture screenshots of every screen in both themes; fix contrast/copy misses.
- [ ] T023 Verify selected screens in the simulator with the live Firebase household and record results in `quickstart.md`/validation notes.
