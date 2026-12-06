# Tasks: Personal Budget Tracking (MoneyFlo)

**Input**: Design documents from `/specs/001-budget-tracking/`

**Prerequisites**: [plan.md](./plan.md), [spec.md](./spec.md), [research.md](./research.md), [data-model.md](./data-model.md), [contracts/](./contracts/), [quickstart.md](./quickstart.md)

**Tests**: Test tasks are included where the specification requires automated checks (security rules, money accuracy, loan calculations, budget aggregation, and free-tier usage) and where the plan calls for them. They are not full TDD gates for every UI element. The user's instruction for this phase was to assume macOS/Xcode will be upgraded, so physical-device validation is a late-phase task rather than a blocker.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing. Every user-created Firestore document's ownership, validation, and field constraints are defined canonically in [data-model.md](./data-model.md); implementing tasks cite the relevant `Entity.field` entries instead of duplicating them.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: User story (US1–US5), only in user-story phases
- Every task includes an exact file path or directory

## Path Conventions

- Mobile app at repository root: `MoneyFlo/`, `MoneyFloTests/`, `MoneyFloUITests/`
- Firebase configuration at repository root: `firestore.rules`, `firestore.indexes.json`
- Rules tests: `tests/firestore-rules/`

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Project initialization, Firebase wiring, and tooling structure

- [ ] T001 Create the Xcode project `MoneyFlo.xcodeproj` at the repository root with a SwiftUI iOS app named MoneyFlo, deployment target iOS 17.0, and `MoneyFloTests` and `MoneyFloUITests` targets, per plan.md.
- [ ] T002 [P] Add the Firebase Apple SDK to `MoneyFlo.xcodeproj` via Swift Package Manager pinned to exact version 11.15.0, and link `FirebaseAuth` and `FirebaseFirestore` to the MoneyFlo app target.
- [ ] T003 Add `MoneyFlo/Resources/GoogleService-Info.plist` to the app target and initialize Firebase with `FirebaseApp.configure()` in `MoneyFlo/App/MoneyFloApp.swift`, confirming the Spark plan and no billing in the Firebase project.
- [ ] T004 [P] Create the source folders `MoneyFlo/App/`, `MoneyFlo/Models/`, `MoneyFlo/Services/`, `MoneyFlo/Features/{Auth,Dashboard,Transactions,Accounts,Budgets,Summaries,Loans,SavingsGoals,Settings}/`, `MoneyFlo/Components/`, `MoneyFlo/Resources/`, `MoneyFloTests/Fakes/`, `MoneyFloUITests/`, and `tests/firestore-rules/`.
- [ ] T005 Create `firestore.rules` and `firestore.indexes.json` at the repository root from [contracts/firestore-security-rules.md](./contracts/firestore-security-rules.md) and [data-model.md](./data-model.md); deploy them to the development Firebase project and verify the project uses Email/Password Authentication and Cloud Firestore on Spark.
- [ ] T006 [P] Create test scaffolding in `MoneyFloTests/Fakes/InMemoryRepository.swift` and `MoneyFloUITests/LaunchHelpers.swift` so services can be tested without live Firebase and UI tests can launch signed-in/signed-out states.
- [ ] T007 Configure `MoneyFlo/Resources/Assets.xcassets` (app icon placeholder, accent color) and app display name "MoneyFlo"; confirm the app builds and launches in the iPhone 15 Pro Max simulator.

**Checkpoint**: Xcode project builds, Firebase connects, rules are deployable.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Core model, repository, auth, sync, rate, and UI infrastructure required by every story

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

- [ ] T008 [P] Implement `MoneyFlo/Services/Money.swift`: Decimal ⇄ integer minor-unit conversion, half-up cent rounding, decimal-string rate parsing, and currency formatting/string labels for INR, CAD, and EUR, covering the `*Minor` and rate fields defined in data-model.md for `Transaction.amountMinor`, `Transaction.baseAmountMinor`, `Transaction.lockedRate`, `Transfer.sourceAmountMinor`, `Transfer.destinationAmountMinor`, `Transfer.lockedRate`, `Account.openingBalanceMinor`, `MonthlyBudget.limitMinor`, `SavingsGoal.targetMinor`, `GoalContribution.amountMinor`, `Loan.balanceMinor`, `LoanPayment.amountMinor`, and `ExchangeRate.rate`.
- [ ] T009 [P] Implement `MoneyFlo/Models/Household.swift` and `MoneyFlo/Models/MemberProfile.swift` as Codable Firestore document models per data-model.md `Household.memberUids`, `Household.baseCurrency`, `Household.createdBy`, `Household.invite`, `Household.activityStartedAt`, `MemberProfile.displayName`, `MemberProfile.avatarColor`, `MemberProfile.remindersEnabled`, and `MemberProfile.manualRateOverrides`.
- [ ] T010 Implement `MoneyFlo/Services/FirestoreRepository.swift`: household-scoped collection paths, Codable mapping, CRUD, batched writes, server timestamps, real-time listeners, paginated date-range queries, and pending-write/error states. Preserve `ownerId` fields from data-model.md (`Account.ownerId`, `Category.ownerId`, `Transaction.ownerId`, `Transfer.ownerId`, `MonthlyBudget.ownerId`, `SavingsGoal.ownerId`, `Loan.ownerId`) and the document-ID convention for `MonthlyBudget` (see data-model.md).
- [ ] T011 Implement `MoneyFlo/Services/AuthService.swift`: Firebase email/password sign-in, sign-up, sign-out, session persistence, and an async auth-state stream consumed by the app shell.
- [ ] T012 Implement `MoneyFlo/Services/HouseholdService.swift`: household creation with a base currency, email-bound single-use invite generation, join flow, exactly-two-member enforcement, and member profile creation, covering data-model.md `Household.memberUids`, `Household.baseCurrency`, `Household.createdBy`, `Household.invite`, `Household.activityStartedAt`, and `MemberProfile.displayName`.
- [ ] T013 Implement `MoneyFlo/Services/SyncCoordinator.swift`: register the minimal active listener set, expose synced/offline/pending states, detect queued writes, and guard against collection-wide listeners per plan.md and research.md.
- [ ] T014 [P] Implement `MoneyFlo/Services/ExchangeRateService.swift`: Frankfurter client per [contracts/exchange-rate-api.md](./contracts/exchange-rate-api.md), Decimal parsing, per-pair cache with staleness, last-known fallback, and per-member manual overrides, covering data-model.md `ExchangeRate.pair`, `ExchangeRate.rate`, `ExchangeRate.source`, `ExchangeRate.timestamp`, `ExchangeRate.stale`, and `MemberProfile.manualRateOverrides`.
- [ ] T015 [P] Implement shared UI components in `MoneyFlo/Components/CurrencyText.swift`, `MoneyFlo/Components/AmountField.swift`, `MoneyFlo/Components/ProfileSwitch.swift`, and `MoneyFlo/Components/SyncStatusView.swift`.
- [ ] T016 Implement `MoneyFlo/App/AppEnvironment.swift` and `MoneyFlo/App/RootView.swift`: dependency injection, auth gate, main TabView shell (Dashboard, Transactions, Budgets, Summaries, Loans, Goals, Settings), and shared profile-scope state.
- [ ] T017 [P] Implement `MoneyFloTests/Fakes/InMemoryRepository.swift` and test fixtures for households, members, accounts, categories, transactions, budgets, goals, and loans so domain services can be tested deterministically.
- [ ] T018 [P] Unit-test `MoneyFloTests/MoneyTests.swift` for minor-unit conversion, half-up rounding, rate parsing, and formatting accuracy.

**Checkpoint**: Foundation ready — user stories can now be implemented in priority order.

---

## Phase 3: User Story 1 — Shared two-member household and ledger (Priority: P1) 🎯 MVP

**Goal**: Two members sign in, form one household, see and sync a shared ledger, switch profile views, and record accounts, categories, transactions, and transfers with owner-only editing.

**Independent Test**: Complete quickstart Scenarios 1–5: create a household on one session, join from a second, record and sync entries, work offline and replay, switch Me/Partner/Household, and verify non-owner edits are blocked.

### Tests for User Story 1

- [ ] T019 [P] [US1] Write Firestore security-rules tests in `tests/firestore-rules/household.rules.test.js` for member reads, non-member denial, third-member rejection, single-use invite, create ownership, and non-owner update/delete denial (contract [contracts/firestore-security-rules.md](./contracts/firestore-security-rules.md)).
- [ ] T020 [P] [US1] Write unit tests in `MoneyFloTests/BalanceEngineTests.swift` for balances, transfers, validation errors, and locked conversion amounts using data-model.md `Account.openingBalanceMinor`, `Transaction.amountMinor`, `Transaction.baseAmountMinor`, `Transfer.sourceAmountMinor`, and `Transfer.destinationAmountMinor`.
- [ ] T021 [P] [US1] Write a UI smoke test in `MoneyFloUITests/QuickEntryUITests.swift` for quick entry, local save, profile switching, and hidden non-owner edit actions.

### Implementation for User Story 1

- [ ] T022 [P] [US1] Implement `MoneyFlo/Models/Account.swift` per data-model.md `Account.name`, `Account.type`, `Account.currency`, `Account.openingBalanceMinor`, and `Account.ownerId`.
- [ ] T023 [P] [US1] Implement `MoneyFlo/Models/Category.swift` per data-model.md `Category.name`, `Category.type`, `Category.isDefault`, `Category.ownerId`, and `Category.active`.
- [ ] T024 [P] [US1] Implement `MoneyFlo/Models/Transaction.swift` per data-model.md `Transaction.type`, `Transaction.amountMinor`, `Transaction.date`, `Transaction.accountId`, `Transaction.categoryId`, `Transaction.description`, `Transaction.note`, `Transaction.ownerId`, `Transaction.baseCurrency`, `Transaction.lockedRate`, `Transaction.baseAmountMinor`, `Transaction.rateSource`, and `Transaction.rateTimestamp`.
- [ ] T025 [P] [US1] Implement `MoneyFlo/Models/Transfer.swift` per data-model.md `Transfer.sourceAccountId`, `Transfer.destinationAccountId`, `Transfer.sourceAmountMinor`, `Transfer.sourceCurrency`, `Transfer.destinationAmountMinor`, `Transfer.destinationCurrency`, `Transfer.lockedRate`, `Transfer.rateSource`, `Transfer.rateTimestamp`, `Transfer.date`, `Transfer.note`, and `Transfer.ownerId`.
- [ ] T026 [US1] Implement `MoneyFlo/Services/BalanceEngine.swift` to derive per-account balances from data-model.md `Account.openingBalanceMinor`, `Transaction.amountMinor`, `Transaction.type`, `Transfer.sourceAmountMinor`, `Transfer.destinationAmountMinor`, `Transfer.sourceAccountId`, and `Transfer.destinationAccountId`; keep transfers out of income/expense totals.
- [ ] T027 [US1] Implement the onboarding UI in `MoneyFlo/Features/Auth/` (sign in, sign up, create household with base currency, invite entry and join), wired to T011/T012 and covering data-model.md `Household.memberUids`, `Household.baseCurrency`, `Household.invite`, and `MemberProfile.displayName`.
- [ ] T028 [US1] Implement `MoneyFlo/Features/Dashboard/QuickEntryView.swift`: single-screen entry with amount, date, category, description, and account required; optional note; owner attribution to the signed-in member; immediate local save; Money and validation from T008/T032.
- [ ] T029 [US1] Implement account management in `MoneyFlo/Features/Accounts/`: create, rename, delete, opening balance, household-unique case-insensitive names, currency immutability after activity, and deletion blocked while referenced by either member, per data-model.md `Account.name`, `Account.currency`, `Account.openingBalanceMinor`, and `Account.ownerId`.
- [ ] T030 [US1] Implement category management in `MoneyFlo/Features/Transactions/CategoryManagementView.swift`: shared read-only defaults, owner-only custom rename/delete, household-unique names, and deletion blocked while referenced by transactions or budgets, per data-model.md `Category.name`, `Category.isDefault`, `Category.ownerId`, and `Category.active`.
- [ ] T031 [US1] Implement transaction history in `MoneyFlo/Features/Transactions/`: date-sorted list, filters by date range/category/type/account/member, pagination, and edit/delete limited to the creator.
- [ ] T032 [US1] Implement `MoneyFlo/Features/Transactions/TransactionValidation.swift` for schema and business validation from data-model.md: positive `Transaction.amountMinor`, valid `Transaction.date`, existing `Transaction.accountId` and `Transaction.categoryId` with matching `Transaction.type`, distinct `Transfer.sourceAccountId`/`Transfer.destinationAccountId`, and a rate for cross-currency transfers.
- [ ] T033 [US1] Implement the transfer flow in `MoneyFlo/Features/Transactions/TransferView.swift`, including cross-currency destination amount calculation, review/override before save, and locked fields per data-model.md `Transfer.lockedRate`, `Transfer.sourceAmountMinor`, `Transfer.sourceCurrency`, `Transfer.destinationAmountMinor`, and `Transfer.destinationCurrency`.
- [ ] T034 [US1] Wire the Me/Partner/Household profile switcher into the dashboard and Settings (`MoneyFlo/Features/Dashboard/ProfileScopePicker.swift`, `MoneyFlo/Features/Settings/SettingsView.swift`), using `MemberProfile.displayName`; switching is view-only and never changes auth identity or entry attribution.
- [ ] T035 [US1] Integrate `MoneyFlo/Services/SyncCoordinator.swift` with `MoneyFlo/App/RootView.swift` and ledger screens so sync status, pending writes, and offline state are visible without blocking entry.
- [ ] T036 [US1] Seed the shared default categories during household creation in `MoneyFlo/Services/HouseholdService.swift`, with `Category.isDefault` = true and read-only behavior.
- [ ] T037 [US1] Compose the main dashboard in `MoneyFlo/Features/Dashboard/DashboardView.swift` with quick entry, recent transactions, account balances, profile switcher, and sync status.
- [ ] T038 [US1] Implement owner-only UI gating across ledger screens (`MoneyFlo/Features/Transactions/`, `MoneyFlo/Features/Accounts/`) so edit/delete controls are hidden for the partner's items, consistent with the Firestore rules.
- [ ] T039 [US1] Implement offline behavior in `MoneyFlo/Services/FirestoreRepository.swift` and ledger views: Firestore persistent cache, local acceptance of writes, pending-write display, and automatic replay when connectivity returns.
- [ ] T040 [US1] Implement ledger edge-case handling and user-facing errors in `MoneyFlo/Features/Transactions/` and `MoneyFlo/Features/Accounts/`: duplicate names, zero/negative amounts, missing fields, same-account transfers, missing rates, and account deletion guards across both members' data.
- [ ] T041 [US1] Add ledger-specific listeners, date-range queries, and pagination in `MoneyFlo/Services/FirestoreRepository.swift` for accounts, categories, and current-month transactions; verify no collection-wide transaction listener is registered.
- [ ] T042 [US1] Validate US1 end-to-end with two simulator sessions per [quickstart.md](./quickstart.md) Scenarios 1–5, fixing defects and recording the validation result.

**Checkpoint**: US1 is functional and independently testable — shared ledger MVP.

---

## Phase 4: User Story 2 — Per-person budgets with household totals and reminders (Priority: P2)

**Goal**: Each member sets personal monthly category budgets; the household view sums both members' budgets, spending, and overspend; budget-exceeded reminders fire on the triggering device.

**Independent Test**: Both members set budgets for the same category, record expenses, and verify personal and household totals, over-budget states, carry-forward, and reminder deduplication.

### Tests for User Story 2

- [ ] T043 [P] [US2] Write unit tests in `MoneyFloTests/BudgetEngineTests.swift` for personal aggregation, household totals, locked-rate conversion, overspend, and percentage calculations using data-model.md `MonthlyBudget.ownerId`, `MonthlyBudget.categoryId`, `MonthlyBudget.month`, `MonthlyBudget.limitMinor`, `Transaction.ownerId`, and `Transaction.baseAmountMinor`.
- [ ] T044 [P] [US2] Write unit tests in `MoneyFloTests/ReminderEngineTests.swift` for episode start/reset, one-reminder-per-episode behavior, denied permission, and disabled reminders.

### Implementation for User Story 2

- [ ] T045 [US2] Implement `MoneyFlo/Models/MonthlyBudget.swift` per data-model.md `MonthlyBudget.ownerId`, `MonthlyBudget.categoryId`, `MonthlyBudget.month`, `MonthlyBudget.limitMinor`, and the `{ownerId}_{categoryId}_{YYYY-MM}` document-ID convention.
- [ ] T046 [US2] Implement `MoneyFlo/Services/BudgetEngine.swift`: personal spent from the owner's expense transactions only, household aggregation, remaining, percentage used, and over-budget detection, using `MonthlyBudget.ownerId`, `MonthlyBudget.categoryId`, `MonthlyBudget.month`, `MonthlyBudget.limitMinor`, `Transaction.ownerId`, `Transaction.type`, and `Transaction.baseAmountMinor`.
- [ ] T047 [US2] Implement local reminder-episode persistence in `MoneyFlo/Services/ReminderStore.swift` with data-model.md `ReminderEpisode` fields (budget reference, `episodeActive`, `reminderSent`); state is device-local and never synced.
- [ ] T048 [US2] Implement `MoneyFlo/Services/ReminderEngine.swift`: detect within→over and over→within transitions, issue at most one reminder per episode, reset correctly, and call the notification service.
- [ ] T049 [US2] Implement `MoneyFlo/Services/NotificationService.swift`: authorization request, foreground presentation delegate, local notification scheduling with privacy-safe content (category and base-currency figures only), and no blocking of saves. Cross-device push is explicitly not implemented.
- [ ] T050 [US2] Implement the personal budgets UI in `MoneyFlo/Features/Budgets/BudgetsView.swift`: list budgets, create/edit own budgets, show limit/spent/remaining/percentage/overspend, and convert spending at locked rates.
- [ ] T051 [US2] Implement the derived household view in `MoneyFlo/Features/Budgets/HouseholdBudgetView.swift`: sum both members' budgets, spending, remaining, and overspend per category; no separate household budget is stored.
- [ ] T052 [US2] Implement the in-app budget-exceeded banner and reminder settings toggle in `MoneyFlo/Features/Budgets/BudgetReminderBanner.swift` and `MoneyFlo/Features/Settings/SettingsView.swift`, using `MemberProfile.remindersEnabled`.
- [ ] T053 [US2] Implement budget editing rules and carry-forward in `MoneyFlo/Features/Budgets/`: only the owner edits, carry forward only the member's own previous-month budgets, and reject partner edits.
- [ ] T054 [US2] Integrate budget recalculation and reminder crossing checks into transaction save/delete/edit and budget save flows via `MoneyFlo/Services/BudgetEngine.swift` and `MoneyFlo/Services/ReminderEngine.swift`.
- [ ] T055 [US2] Add a UI test in `MoneyFloUITests/BudgetReminderUITests.swift` for personal vs household totals, over-budget indication, and a single reminder per episode.

**Checkpoint**: US1 and US2 both work independently.

---

## Phase 5: User Story 3 — Shared summaries with profile and currency switching (Priority: P3)

**Goal**: Monthly and multi-month summaries for Me/Partner/Household, with filters, charts, and display-currency switching.

**Independent Test**: With data from both members across currencies, open summaries, switch scope and display currency, filter, and confirm exact reconciliation.

### Tests for User Story 3

- [ ] T056 [P] [US3] Write unit tests in `MoneyFloTests/SummaryEngineTests.swift` for income/expense/net/category totals, account reconciliation, scope filtering, transfer exclusion, and locked-rate rounding using data-model.md `Transaction.baseAmountMinor`, `Transaction.ownerId`, `Transaction.type`, `Transfer.*`, and `Account.openingBalanceMinor`.

### Implementation for User Story 3

- [ ] T057 [US3] Implement `MoneyFlo/Services/SummaryEngine.swift`: monthly totals (income, expenses, net, category breakdown, per-account balances) for Me/Partner/Household scopes, using `Transaction.baseAmountMinor`, `Transaction.ownerId`, `Transaction.type`, `Transaction.accountId`, `Account.openingBalanceMinor`, and excluding transfers.
- [ ] T058 [US3] Implement multi-month comparison aggregation in `MoneyFlo/Services/SummaryEngine.swift` for a selected date range and scope.
- [ ] T059 [US3] Implement `MoneyFlo/Features/Summaries/SummariesView.swift` with scope selector, category/type/account filters, monthly summary tiles, and a Swift Charts category breakdown.
- [ ] T060 [US3] Implement `MoneyFlo/Features/Summaries/MonthComparisonView.swift` with side-by-side month totals and trend charts.
- [ ] T061 [US3] Implement the display-currency switcher in `MoneyFlo/Features/Summaries/` using `ExchangeRate.rate`, `ExchangeRate.source`, and `ExchangeRate.timestamp`; conversions are display-only, labeled with rate source, and never mutate stored values or budgets.
- [ ] T062 [US3] Implement summary query pagination, date-range caching, and in-memory aggregation in `MoneyFlo/Services/SummaryEngine.swift` and `MoneyFlo/Services/FirestoreRepository.swift`, targeting the free-tier read constraints.
- [ ] T063 [US3] Add a UI test in `MoneyFloUITests/SummaryUITests.swift` for profile scope switching, filters, and currency-display switching.
- [ ] T064 [US3] Add a 10,000-transaction seed fixture and a performance test for monthly and multi-month summary rendering against [spec.md](./spec.md) SC-011.

**Checkpoint**: US1–US3 work independently.

---

## Phase 6: User Story 4 — Loan payoff planner (Priority: P4)

**Goal**: Shared loan screen with Me/Partner/Household totals, target-date suggestions, contribution-based projections, and owner-only payments.

**Independent Test**: Add loans as each member, verify scope totals, compute suggestions and projections, log payments as owner, and verify the partner cannot modify them.

### Tests for User Story 4

- [ ] T065 [P] [US4] Write unit tests in `MoneyFloTests/LoanPlannerTests.swift` for amortized payments, 0% loans, avalanche projection, insufficient-contribution warnings, and rounding, using data-model.md `Loan.balanceMinor`, `Loan.annualRate`, `Loan.ownerId`, `LoanPayment.amountMinor`, and `LoanPayment.date`.

### Implementation for User Story 4

- [ ] T066 [P] [US4] Implement `MoneyFlo/Models/Loan.swift` per data-model.md `Loan.name`, `Loan.balanceMinor`, `Loan.annualRate`, `Loan.ownerId`, and `Loan.status`.
- [ ] T067 [P] [US4] Implement `MoneyFlo/Models/LoanPayment.swift` per data-model.md `LoanPayment.amountMinor`, `LoanPayment.date`, and `LoanPayment.ownerId`.
- [ ] T068 [US4] Implement `MoneyFlo/Services/LoanPlanner.swift`: Decimal amortization for target dates, monthly simulation with highest-interest-first allocation, projected closure date, minimum-contribution warning, and cent/month rounding.
- [ ] T069 [US4] Implement `MoneyFlo/Features/Loans/LoansView.swift`: shared loan list with owner labels, scope selector (Me/Partner/Household), total debt, and add/edit/delete for own loans.
- [ ] T070 [US4] Implement `MoneyFlo/Features/Loans/LoanPlanView.swift`: target closure date validation (at least one full month ahead), suggested monthly contribution, planned contribution input, projected closure date, and no-payoff warning, using `Loan.balanceMinor` and `Loan.annualRate`.
- [ ] T071 [US4] Implement `MoneyFlo/Features/Loans/LoanPaymentView.swift`: owner-only payment logging, immediate balance reduction, edit/delete restoration, amount ≤ balance, and no future dates per data-model.md `LoanPayment.amountMinor`, `LoanPayment.date`, `LoanPayment.ownerId`, and `Loan.balanceMinor`.
- [ ] T072 [US4] Implement paid-off status, active-total exclusion, scope recalculation, and owner-only edit gating in `MoneyFlo/Features/Loans/` and `MoneyFlo/Services/LoanPlanner.swift`, per data-model.md `Loan.status`.
- [ ] T073 [US4] Add a UI test in `MoneyFloUITests/LoanPlannerUITests.swift` for scope totals, target-date suggestion, contribution projection, and owner-only payments.
- [ ] T074 [US4] Handle US4 edge cases in `MoneyFlo/Features/Loans/`: past/current target dates, 0%/missing rates, payments exceeding balance, future-dated payments, and deletion with confirmation.

**Checkpoint**: US1–US4 work independently.

---

## Phase 7: User Story 5 — Savings goals for two members (Priority: P5)

**Goal**: Per-member savings goals visible to both, with owner-only contributions and progress/status tracking.

**Independent Test**: Both members create goals, view each other's goals, contribute only to their own, and verify progress, achieved, overdue, and completed states.

### Tests for User Story 5

- [ ] T075 [P] [US5] Write unit tests in `MoneyFloTests/SavingsGoalTests.swift` for progress, achieved capping, overdue status, completion, and owner-only contribution rules using data-model.md `SavingsGoal.targetMinor`, `SavingsGoal.status`, `GoalContribution.amountMinor`, and `GoalContribution.ownerId`.

### Implementation for User Story 5

- [ ] T076 [P] [US5] Implement `MoneyFlo/Models/SavingsGoal.swift` per data-model.md `SavingsGoal.name`, `SavingsGoal.targetMinor`, `SavingsGoal.targetDate`, `SavingsGoal.ownerId`, and `SavingsGoal.status`.
- [ ] T077 [P] [US5] Implement `MoneyFlo/Models/GoalContribution.swift` per data-model.md `GoalContribution.amountMinor`, `GoalContribution.date`, `GoalContribution.note`, and `GoalContribution.ownerId`.
- [ ] T078 [US5] Implement `MoneyFlo/Features/SavingsGoals/GoalsView.swift`: Me/Partner/Household scope filters, goal list with progress, create/edit/delete for own goals, and visibility of the partner's goals.
- [ ] T079 [US5] Implement `MoneyFlo/Features/SavingsGoals/GoalDetailView.swift`: contributions list, add/edit/delete for the goal owner, progress/remaining/status display, achieved and overdue states, and archiving after achievement.
- [ ] T080 [US5] Add a UI test in `MoneyFloUITests/SavingsGoalsUITests.swift` for shared visibility, owner-only contributions, and status transitions.
- [ ] T081 [US5] Handle US5 edge cases in `MoneyFlo/Features/SavingsGoals/`: deleting a goal with confirmation, contributions beyond target, overdue calculation, and non-owner edit rejection.

**Checkpoint**: All five user stories are independently functional.

---

## Phase 8: Polish & Cross-Cutting Concerns

**Purpose**: Security hardening, performance, free-tier safety, accessibility, and physical-device validation

- [ ] T082 [P] Expand the Firestore security-rules test suite in `tests/firestore-rules/` to cover every collection and the full ownership matrix in [contracts/firestore-security-rules.md](./contracts/firestore-security-rules.md), including default-category immutability, base-currency immutability, and invite reuse.
- [ ] T083 [P] Accessibility and Dynamic Type audit across `MoneyFlo/Features/` and `MoneyFlo/Components/`: labels, hints, contrast, and large-text layouts.
- [ ] T084 [P] Add consistent empty, loading, error, offline, pending-sync, and free-tier-limit states across `MoneyFlo/Features/` per data-model.md sync states; never lose queued entries.
- [ ] T085 [P] Privacy audit: verify no analytics/advertising SDKs, rate requests send only currency codes, notification content excludes transaction descriptions/account names, and only the two members can read Firestore data.
- [ ] T086 Integrate deletion safeguards across `MoneyFlo/Features/Accounts/`, `MoneyFlo/Features/Transactions/CategoryManagementView.swift`, and `MoneyFlo/Features/Loans/`, covering `Account.name`, `Account.currency`, `Category.name`, `Category.isDefault`, `Loan.status`, and data-model.md deletion rules.
- [ ] T087 Run the free-tier usage model with 10,000 seeded transactions and two-member app sessions via `MoneyFloTests/QuotaModelTests.swift`; verify reads/writes/deletes remain within Spark quotas and record results in `specs/001-budget-tracking/validation/usage-model.md` against SC-026.
- [ ] T088 Validate performance targets in `MoneyFloTests/PerformanceTests.swift` and [quickstart.md](./quickstart.md) for [spec.md](./spec.md) SC-011 and SC-002 on the simulator, including summary rendering, sync latency, and quick-entry timing.
- [ ] T089 Run every end-to-end scenario in [quickstart.md](./quickstart.md) (Scenarios 1–12) and fix defects; record pass/fail results.
- [ ] T090 Upgrade macOS and Xcode to versions supporting the iPhone 18 Pro Max, configure signing with a free Apple developer account, enable Developer Mode, and trust the Mac (quickstart §3).
- [ ] T091 Build, install, and validate on the user's iPhone 18 Pro Max per [quickstart.md](./quickstart.md) §3: household join, sync, notifications, offline behavior, and all core flows; fix device-specific issues (assumes the toolchain upgrade from T090).
- [ ] T092 Prepare release configuration: final app icon/name, version/build numbering, production Firestore rules deployment, no billing enabled, and sign-in test accounts documented.
- [ ] T093 Write `README.md` with setup, Firebase configuration, build/test commands, architecture overview, and the free-tier/quota caveats.
- [ ] T094 Final code review and cleanup across `MoneyFlo/`: remove dead code, verify file organization matches plan.md, rerun the full unit/UI/rules test suites, and confirm every task above is complete or explicitly deferred.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies — start immediately.
- **Foundational (Phase 2)**: Depends on Setup — blocks every user story.
- **User Stories (Phases 3–7)**: All depend on Foundational. US1 must be implemented first because it delivers authentication, household membership, and the ledger that all other stories reference. US2–US5 can then be developed in parallel if capacity allows; each is independently testable with seeded/household data.
- **Polish (Phase 8)**: Depends on the user stories you intend to ship; T090–T091 also depend on the macOS/Xcode upgrade assumed by the user.

### User Story Dependencies

- **US1 (P1)**: Foundational only — MVP.
- **US2 (P2)**: Depends on US1 for members, categories, accounts, and transactions.
- **US3 (P3)**: Depends on US1; independent of US2 (summaries use transactions, not budgets).
- **US4 (P4)**: Depends on US1 for identity/household; independent of US2/US3.
- **US5 (P5)**: Depends on US1 for identity/household; independent of US2–US4.

### Within Each User Story

- Tests (where included) are written first and expected to fail.
- Models before services; services before screens.
- Owner-only behavior is implemented in both UI and Firestore rules.
- Validate each story at its checkpoint before starting the next priority.

### Parallel Opportunities

- Setup: T002, T004, T006 after T001.
- Foundational: T008, T009, T014, T015, T017, T018 in parallel where files differ.
- US1: T019–T021 (tests) in parallel; T022–T025 (models) in parallel; remaining implementation mostly sequential by dependency.
- US2–US5 tests within each phase are parallel; models within each phase are parallel.
- Once US1 is complete, US2, US3, US4, and US5 can be staffed in parallel by different developers.

---

## Parallel Example: User Story 1

```bash
# Tests (write first):
Task: "Firestore rules tests in tests/firestore-rules/household.rules.test.js"
Task: "BalanceEngine tests in MoneyFloTests/BalanceEngineTests.swift"
Task: "Quick entry/profile UI test in MoneyFloUITests/QuickEntryUITests.swift"

# Models (different files):
Task: "Account model in MoneyFlo/Models/Account.swift"
Task: "Category model in MoneyFlo/Models/Category.swift"
Task: "Transaction model in MoneyFlo/Models/Transaction.swift"
Task: "Transfer model in MoneyFlo/Models/Transfer.swift"
```

## Parallel Example: After US1

```bash
# Different story slices can proceed independently:
Task: "US2 per-person budgets in MoneyFlo/Features/Budgets/ and BudgetEngine"
Task: "US3 summaries in MoneyFlo/Features/Summaries/ and SummaryEngine"
Task: "US4 loans in MoneyFlo/Features/Loans/ and LoanPlanner"
Task: "US5 goals in MoneyFlo/Features/SavingsGoals/ and goal models"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1 (Setup).
2. Complete Phase 2 (Foundational).
3. Complete Phase 3 (US1).
4. **STOP and Validate**: run quickstart Scenarios 1–5 with two sessions; confirm shared ledger, sync, offline, profile switching, and edit-own.
5. Demo the shared ledger.

### Incremental Delivery

1. Setup + Foundational → project and Firebase ready.
2. US1 → shared ledger MVP.
3. US2 → per-person budgets and reminders.
4. US3 → summaries and currency switching.
5. US4 → loan payoff planning.
6. US5 → savings goals.
7. Polish → security, quotas, performance, accessibility, and physical-device validation.

### Physical-device path

The user asked to assume the environment will be upgraded. Complete T090 (macOS/Xcode upgrade and signing) after the core app is stable, then run T091 on the iPhone 18 Pro Max. Until then, use two iOS 17.5 simulator sessions as specified in [quickstart.md](./quickstart.md).

---

## Notes

- `[P]` marks tasks that can run in parallel with other tasks in the same phase when files do not overlap.
- Every field constraint is canonical in [data-model.md](./data-model.md); tasks cite `Entity.field` there rather than restating validation prose.
- Firestore security rules are the authority for two-member access and owner-only editing; UI gating is a usability layer.
- No task may enable Firebase billing or add analytics/advertising SDKs.
- Commit after each task or logical group, and validate at each story checkpoint.

---

## Phase 9: Convergence

- [x] T095 Keep account-linked loan payments but reconcile them correctly: convert base-currency amounts to the account currency at a locked rate, record the account debit and adjustment, reverse/reapply on edit/delete, and keep them out of income, expense, budget, and summary totals per FR-059/FR-062/FR-063 (`contradicts`).
- [x] T096 Honor `MemberProfile.remindersEnabled` in `evaluateBudgetAlerts` and format reminder/in-app figures in the household base currency per FR-043/FR-044 (`contradicts`).
- [x] T097 Replace the unconditional `.synced` status with real offline/pending/synced states, surface Firestore listener errors instead of discarding them, and add free-tier limit messaging per FR-008/FR-010/T013/T035/T084 (`partial`).
- [ ] T098 Replace household-wide listeners on all 17 collections with the minimal active listener set plus date-range/limited pagination queries per plan/T041/T062/SC-026 (`contradicts`).
- [ ] T099 Add profile editing for the signed-in member (display name at minimum) in Settings per FR-002 (`missing`).
- [ ] T100 Add transaction-history filters (date range, category, income/expense, account, member) plus pagination and sorting per FR-026/T031 (`missing`).
- [ ] T101 Add creator-only transfer edit/delete and cross-currency destination-amount review/override before save per FR-016/FR-017/T033 (`partial`).
- [ ] T102 Add manual exchange-rate override entry and a persistent last-known-rate fallback with source/timestamp display per FR-030/FR-033/FR-035 (`missing`).
- [ ] T103 Add one-action budget carry-forward from the previous month for the member's own budgets per FR-041/T053 (`missing`).
- [ ] T104 Add goal edit/delete, contribution history/edit/delete, and the completed/archive transition per FR-049/FR-050/FR-051/FR-052/T078/T079/T081 (`partial`).
- [ ] T105 Add per-account balances, multi-month comparison, and category/type/account filters to summaries per FR-046/FR-047/FR-048/T057–T060 (`partial`).
- [ ] T106 Add loan edit/delete with payment-history confirmation, payment history edit/delete, and target-closure-date validation per FR-055/FR-056/FR-059/FR-063/T070/T071/T074 (`partial`).
- [ ] T107 Allow custom-category rename by its creator and account-currency changes while an account has no activity per FR-022/FR-014/T029/T030 (`partial`).
- [ ] T108 Add Firestore security-rules tests for every collection and the ownership matrix, deploy the current `firestore.rules`, and verify `accountAdjustments` and all other collections no longer return permission errors per FR-005/SC-005/SC-006/T019/T082/T092 (`missing`).
- [ ] T109 Add the remaining unit and UI test suites: reminder episodes, summaries, goals, exchange rates, repository/quota model, performance, household sync, budgets, and loans per T044/T055/T056/T063/T064/T073/T075/T080/T087/T088 (`missing`).
- [ ] T110 Update the spec/plan/data model to cover Bills, Receivables, Net Worth, account adjustments, the widget, and extra dashboard cards, or mark them explicitly out of scope per plan scope (`unrequested`).
- [ ] T111 Add `README.md` and release configuration (version/build, production rules deployment, no billing, test-account documentation) per T092/T093 (`missing`).
