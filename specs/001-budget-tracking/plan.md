# Implementation Plan: Personal Budget Tracking

**Branch**: `001-budget-tracking` | **Date**: 2026-12-05 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/001-budget-tracking/spec.md`

## Summary

MoneyFlo is a native iOS app for a **two-member household**: the user and her husband share one synced financial workspace across their iPhones with separate profiles, per-person budgets, a derived household view, and view-all/edit-own permissions. The app will be built with SwiftUI and backed by **Firebase Authentication + Cloud Firestore on the free Spark plan**, so there is no server to run and no hosting bill. Firestore's offline persistence keeps the app usable without connectivity and syncs queued changes when online. Exchange rates for INR/CAD/EUR come from Frankfurter (ECB data) with locked rates at entry and manual overrides. Budget-exceeded reminders are delivered in-app and as iOS local notifications on the device where the crossing occurs. The deployment target is iOS 17.0, built with the installed Xcode 15.4; the Firebase SDK is pinned to 11.15.0 because Firebase 12+ requires Xcode 16.2+. Physical testing on the iPhone 18 Pro Max requires a newer Xcode (documented in [quickstart.md](./quickstart.md)).

## Technical Context

**Language/Version**: Swift 5.10, Xcode 15.4 (installed), iOS 17.0 deployment target (iOS 17.5 SDK)

**Primary Dependencies**:
- Firebase Authentication and Cloud Firestore, pinned to **Firebase Apple SDK 11.15.0** (the final 11.x release; 12.x requires Xcode 16.2+, 13.x requires Xcode 26.2+, so 11.15.0 is the newest compatible with the installed Xcode 15.4)
- SwiftUI, Swift Charts, Foundation, UserNotifications, URLSession — Apple frameworks only otherwise, no third-party packages beyond Firebase

**Storage**: Cloud Firestore (free Spark plan) as the shared source of truth, with local Firestore persistence/cache for offline use. Firebase Authentication manages the two member accounts. Money is stored as integer minor units (cents) and rates as decimal strings to avoid Firestore's double-precision number limits. No server component.

**Testing**: XCTest unit tests for money, budget, loan, rate-lock, and reminder logic; repository protocols with fake/in-memory implementations for sync tests; Firebase Emulator Suite or the shared dev project for integration checks; security-rules tests for the edit-own and two-member rules; XCUITest smoke tests; manual two-phone validation.

**Target Platform**: iOS 17.0+ on iPhone. Build and simulator validation with Xcode 15.4 / iOS 17.5 SDK (iPhone 15 Pro Max simulator available). The user's iPhone 18 Pro Max requires a newer Xcode/iOS SDK; the currently connected iPhone 12 appears as `unavailable`.

**Project Type**: Mobile app — single iOS application target plus Firebase configuration files; no backend server (Firebase is managed by the provider).

**Performance Goals**: Local saves and recalculations within 1 second; cross-phone sync within 5 seconds when online; monthly and multi-month summaries within 2 seconds for 10,000 transactions; loan plan recalculation within 1 second; routine expense entry in 15 seconds or fewer.

**Constraints**:
- Firebase Spark quotas verified on 2026-12-05: 50K document reads/day, 20K writes/day, 20K deletes/day, 1 GiB storage, 10 GiB/month egress. Sync design must avoid full-collection listeners.
- Only two authenticated members; edit-own enforced by Firestore security rules.
- Offline-first with queued writes and last-write-wins per item.
- No push notifications; local notifications only (cross-device push would require paid Apple push entitlements).
- No financial data to third parties except the household's Firestore project and currency codes sent to Frankfurter.
- Free Apple developer account for personal device builds; provisioning expires weekly.

**Scale/Scope**: Exactly two members, one household, ~8–12 screens, 3 currencies, up to 10,000 transactions over 5 years, multiple accounts/loans/goals.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

`.specify/memory/constitution.md` is still the unratified template: no core principles, gates, or governance rules are defined. No constitution gates are in force. The plan voluntarily applies the spec's constraints: free-tier operation, two-member access, owner-only editing, decimal money accuracy, offline resilience, and no third-party analytics. Recommendation: ratify the constitution with `/speckit-constitution` if formal principles should govern implementation.

**Post-Phase 1 re-check**: No ratified constitution or gates exist; no violations introduced. The Firebase dependency is justified by the explicit zero-hosting requirement and is mitigated by abstraction behind repository protocols, security rules, and free-tier-aware query design.

## Project Structure

### Documentation (this feature)

```text
specs/001-budget-tracking/
├── plan.md              # This file (/speckit-plan command output)
├── research.md          # Phase 0 output (/speckit-plan command)
├── data-model.md        # Phase 1 output (/speckit-plan command)
├── quickstart.md        # Phase 1 output (/speckit-plan command)
├── contracts/
│   ├── exchange-rate-api.md
│   └── firestore-security-rules.md
└── tasks.md             # Phase 2 output (/speckit-tasks command - NOT created by /speckit-plan)
```

### Source Code (repository root)

```text
MoneyFlo.xcodeproj
firestore.rules
firestore.indexes.json

MoneyFlo/
├── App/
│   ├── MoneyFloApp.swift            # App entry, FirebaseApp.configure()
│   ├── AppEnvironment.swift         # Dependency container, services
│   └── RootView.swift               # Auth gate + main TabView
├── Models/
│   ├── Household.swift
│   ├── MemberProfile.swift
│   ├── Account.swift
│   ├── Transaction.swift
│   ├── Transfer.swift
│   ├── Category.swift
│   ├── MonthlyBudget.swift
│   ├── ExchangeRate.swift
│   ├── SavingsGoal.swift
│   ├── GoalContribution.swift
│   ├── Loan.swift
│   └── LoanPayment.swift
├── Services/
│   ├── AuthService.swift            # Firebase Auth sign-in/sign-up/session
│   ├── HouseholdService.swift       # Create/join household, invite flow, members
│   ├── FirestoreRepository.swift    # Collection paths, CRUD, listeners, paging
│   ├── SyncCoordinator.swift        # Listeners, cache status, queued-write visibility
│   ├── Money.swift                  # Minor-unit Decimal helpers and formatting
│   ├── BalanceEngine.swift          # Account balances
│   ├── BudgetEngine.swift           # Personal and household budget aggregation
│   ├── LoanPlanner.swift            # Amortization and avalanche projection
│   ├── ExchangeRateService.swift    # Frankfurter client, cache, per-member overrides
│   ├── NotificationService.swift    # Authorization and local notifications
│   └── ReminderEngine.swift         # Budget reminder episode state
├── Features/
│   ├── Auth/                        # Sign in, sign up, household create/join
│   ├── Dashboard/                   # Main screen and quick entry
│   ├── Transactions/
│   ├── Accounts/
│   ├── Budgets/
│   ├── Summaries/
│   ├── Loans/
│   ├── SavingsGoals/
│   └── Settings/
├── Components/
│   ├── CurrencyText.swift
│   ├── AmountField.swift
│   ├── ProfileSwitch.swift
│   └── SyncStatusView.swift
└── Resources/
    └── GoogleService-Info.plist     # Firebase app config (non-secret; environment-specific)

MoneyFloTests/
├── MoneyTests.swift
├── BalanceEngineTests.swift
├── BudgetEngineTests.swift
├── LoanPlannerTests.swift
├── ExchangeRateServiceTests.swift
├── ReminderEngineTests.swift
├── FirestoreRepositoryTests.swift
└── Fakes/

MoneyFloUITests/
├── QuickEntryUITests.swift
├── HouseholdSyncUITests.swift
└── LoanPlannerUITests.swift
```

**Structure Decision**: Single iOS application target with feature folders, plus repository/service abstractions around Firebase so domain and sync logic can be unit-tested with fakes. Firestore paths and security rules are defined once in `FirestoreRepository` and `firestore.rules`. The design deliberately avoids a generic sync engine and relies on Firestore offline persistence; a custom layer would add risk and cost for a two-user app.

## Implementation Approach

1. **Firebase foundation**: Firebase project on Spark, Auth email/password, Firestore database, security rules, app configuration, repository protocol + Firestore implementation.
2. **Household onboarding**: Sign-in, household creation, single-use invite join, two-member enforcement, profile switcher (Me/Partner/Household).
3. **Ledger**: Accounts, categories, transactions, transfers, quick entry, locked rates, balances, offline queue and sync status.
4. **Budgeting**: Per-person monthly budgets, household derivation, over-budget reminders and settings.
5. **Reporting**: Monthly and multi-month summaries with scope and display-currency switching; free-tier-aware query and caching strategy.
6. **Planning**: Savings goals and loan payoff planner with scope-aware plans.
7. **Validation**: Domain unit tests, security-rules tests, UI smoke tests, simulator validation across two simulated sessions, then physical-device validation after the toolchain upgrade.

## Complexity Tracking

> No constitution violations. The Firebase dependency and security-rule layer are the primary complexity and are justified below.

| Area | Why Needed | Simpler Alternative Rejected Because |
|------|------------|--------------------------------------|
| Firebase (Auth + Firestore) | Two phones must share data with no hosting bill; user selected the free Firebase plan | Local-only storage fails the shared-data requirement; CloudKit sharing requires a paid Apple Developer Program membership |
| Firestore security rules | Enforce two-member access and edit-own permissions server-side, independent of the UI | UI-only enforcement can be bypassed and does not satisfy the permission requirement |
| Repository abstraction over Firestore | Keeps domain logic testable and swappable while the sync backend is a third-party service | Direct Firestore calls everywhere would make the critical money/budget logic untestable |
| Offline cache + queued writes | The app must remain usable without connectivity and never lose entries | Online-only writing fails the offline requirement and risks data loss |
