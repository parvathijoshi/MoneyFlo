# Quickstart & Validation Guide: MoneyFlo

**Feature**: Personal Budget Tracking | **Date**: 2026-12-05
**Plan**: [plan.md](./plan.md) | **Data model**: [data-model.md](./data-model.md)

This guide describes how to set up the development environment, run the app, and validate the feature end to end after implementation. It intentionally contains no application implementation code.

---

## 1. Prerequisites

### Development machine

| Item | Current status | Requirement |
|------|----------------|-------------|
| macOS | 14.5 (Darwin 23.5.0) | Current for simulator builds |
| Xcode | 15.4 at `/Applications/Xcode.app` | Use this for iOS 17.5 simulator builds |
| iOS simulator | iPhone 15 Pro Max (iOS 17.5) | Installed and available |
| Firebase SDK | Not yet added | Pin Firebase Apple SDK **11.15.0** via Swift Package Manager |
| Firebase CLI | Not installed | Optional; use the Firebase Console to deploy rules if preferred |
| Physical iPhone | iPhone 12 connected but `unavailable`; iPhone 18 Pro Max requires newer Xcode | See device-testing section |

Xcode is installed but the active developer directory points at Command Line Tools. Use one of:

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
# or, with admin rights:
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

### Firebase (Spark plan, no billing)

1. Create a Firebase project at `console.firebase.google.com` (for example `moneyflo-dev`). **Decline Google Analytics** (no analytics is permitted).
2. Add an iOS app with the bundle identifier used by the Xcode project (for example `com.parvathijoshi.moneyflo`). Download `GoogleService-Info.plist` and add it to the app target.
3. **Authentication** → Sign-in method → enable **Email/Password**. Create two test accounts (one per partner) through the app's sign-up flow or the console.
4. **Firestore Database** → create a database in production mode. Deploy the rules from `firestore.rules` (Firebase CLI or Console → Rules). Deploy `firestore.indexes.json` or create the listed composite indexes in the Console.
5. Confirm the project is on the **Spark** plan and no payment method/billing account is attached.
6. Note the free quotas: 50K reads/day, 20K writes/day, 20K deletes/day, 1 GiB storage, 10 GiB/month egress.

**Firebase SDK version constraint**: Firebase 12.x requires Xcode 16.2+ and 13.x requires Xcode 26.2+; the installed Xcode 15.4 can only resolve **11.15.0**. Do not select "Up to Next Major" versions.

### Xcode project setup

- Create an iOS App project named `MoneyFlo` with SwiftUI and Swift, deployment target **iOS 17.0**.
- Add the Firebase Apple SDK package (`https://github.com/firebase/firebase-ios-sdk`) with a rule pinning **exact 11.15.0**, and add the `FirebaseAuth` and `FirebaseFirestore` products to the MoneyFlo target.
- Add the test targets (`MoneyFloTests`, `MoneyFloUITests`).
- Add `GoogleService-Info.plist` to the app target (not to tests).
- Configure the two test **accounts** in Firebase Auth and keep their credentials for validation.

---

## 2. Build and run (simulator)

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer

# Build
xcodebuild -project MoneyFlo.xcodeproj -scheme MoneyFlo \
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro Max' build

# Run tests
xcodebuild test -project MoneyFlo.xcodeproj -scheme MoneyFlo \
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro Max'

# Open in Xcode
open MoneyFlo.xcodeproj
```

### Two-member validation in simulators

Use two simulator instances (or one simulator plus a physical device) so each can be signed in as a different member:

```bash
xcrun simctl boot "iPhone 15 Pro Max"
xcrun simctl boot "iPhone 15"   # second instance
open -a Simulator
```

Install and launch the app in each simulator (Xcode Run with different destinations or `simctl install`), then sign in as member A on one and member B on the other. The household is created by member A; member B joins with the invite code.

---

## 3. Physical-device testing

### iPhone 18 Pro Max

The installed Xcode 15.4 cannot deploy to an iPhone 18 Pro Max running a newer iOS. Required steps:

1. Upgrade macOS and install an Xcode version supporting the device's iOS release.
2. Sign in to Xcode with an Apple ID (free personal team is sufficient for local builds; profiles expire in ~7 days and must be re-installed).
3. On the iPhone: Settings → Privacy & Security → Developer Mode → On; connect and trust the Mac.
4. Set the project's Signing Team to your personal team, confirm the bundle identifier is unique, and select the iPhone as the run destination.
5. Local notifications do **not** require a paid Apple Developer Program.

### Currently connected iPhone 12

`devicectl` lists it as `unavailable`. Unlock the phone, trust this Mac, enable Developer Mode, and update it to an iOS version supported by Xcode 15.4 (or upgrade Xcode). It can then serve as a second test device.

---

## 4. End-to-end validation scenarios

Run these after implementation. Each scenario maps to the spec's user stories and success criteria.

### Scenario 1 — Household setup, join, and two-member cap (US1 / SC-001, SC-006)

1. Fresh install as member A: sign up, create household, choose base currency (e.g., CAD).
2. Confirm Me and Household views exist and an account can be created.
3. From a second simulator/device, sign in as member B with the invite; confirm the join succeeds and both profiles are visible.
4. Attempt to join with a third account and a reused invite.
**Expected**: third attempt rejected; invite invalid after B joins; both members see both profiles.

### Scenario 2 — Real-time sync and attribution (US1 / SC-002)

1. Both members online. A records an expense and B records an income.
2. Watch both devices.
**Expected**: each entry appears on the other phone within 5 seconds, attributed to its creator; balances update on both.

### Scenario 3 — Offline capture and replay (US1 / SC-003)

1. Put one device in airplane mode (or disable network). Record two transactions.
2. Restore connectivity.
**Expected**: entries appear immediately locally, show pending sync, then sync without loss; totals reconcile on both devices.

### Scenario 4 — Profile switching and edit-own (US1 / FR-005 / SC-004, SC-005)

1. On A's device, switch Me → Partner → Household.
2. Open an entry created by B. Try to edit/delete it (UI and, optionally, a rules test).
3. Attempt an API/rules-level update of B's entry with A's credentials.
**Expected**: switching is one action and immediate; B's entry is visible but not editable; the direct write is rejected by rules.

### Scenario 5 — Accounts, currencies, and transfers (US1 / SC-015, SC-018, SC-019)

1. A creates a CAD checking account and an INR savings account with opening balances.
2. Record income and expenses in each; record a same-currency transfer and a CAD→INR transfer.
3. Review/override the cross-currency rate before saving.
4. Simulate a rate-service failure and record another cross-currency entry with a manual rate.
**Expected**: balances update correctly in each currency; the destination amount uses the locked rate; transfers never appear as income/expense; manual fallback works and never blocks saving.

### Scenario 6 — Personal budgets and household totals (US2 / SC-007)

1. A sets 300 CAD Groceries; B sets 200 CAD Groceries for the current month.
2. A records 50 CAD and B records 40 CAD of Groceries expenses.
3. Optionally record expenses in EUR accounts and confirm conversion at locked rates.
**Expected**: personal views show 50/250 and 40/160; Household shows 90 spent / 410 remaining; combined budget 500; transfers excluded.

### Scenario 7 — Budget-exceeded reminder (US2 / SC-024, SC-025)

1. Enable notifications for A; record an expense crossing A's budget.
2. Record additional over-budget expenses.
3. Deny permission on B and repeat a crossing; then disable reminders.
**Expected**: A sees one in-app reminder and one local notification per episode, within ~1 second; no duplicate reminders; B still sees the in-app reminder when permission is denied; disabled reminders suppress alerts but the over-budget indicator remains; saving always succeeds.

### Scenario 8 — Summaries, scope, and display currency (US3 / SC-011, SC-012, SC-017)

1. With both members' transactions across currencies, open the Household summary and switch to Me and Partner.
2. Apply category/account filters; switch display currency INR → CAD → EUR.
3. Compare months.
**Expected**: totals reconcile to the cent using locked rates; scope and filters change only the intended data; currency switching is one action and clearly labeled; stored values and budgets do not change.

### Scenario 9 — Loan payoff planner (US4 / SC-020–SC-023)

1. A adds a 1,000 CAD loan, B adds a 2,000 CAD loan; set rates.
2. Select Me, Partner, Household; verify total debt.
3. Set a target date 12 months out; check the suggested monthly contribution (for 1,200 at 12%, ~106.62).
4. Enter a planned monthly contribution and verify the projected payoff date and avalanche behavior; test a contribution below monthly interest.
5. Log a payment as the owner; attempt as the other member.
**Expected**: totals/plans per scope are correct; suggestions are sufficient; warning and minimum appear when debt never pays off; payments reduce balances and recalc; non-owner actions are rejected.

### Scenario 10 — Savings goals (US5)

1. A creates a 5,000 CAD goal and contributes 1,250; B views it.
2. B attempts to add or edit a contribution; A edits/deletes a contribution; A marks the goal completed after it is achieved.
**Expected**: progress shows 25%/3,750, visible to both; only the owner can modify; status transitions work.

### Scenario 11 — Free-tier usage (SC-026)

1. Seed ~10,000 transactions (test helper).
2. Simulate two members opening the app, browsing current and historical months, and editing over a day.
3. Check Firebase Console usage.
**Expected**: reads/writes/deletes stay within Spark quotas; no billing is enabled; the app surfaces a clear limit warning if quotas are approached.

### Scenario 12 — Deletion and validation guards

- Attempt to delete a category used by either member; attempt to delete an account with activity; create duplicate account/category names; enter zero/negative amounts; set a past target date for a loan; log a payment exceeding the balance or dated in the future.
**Expected**: each action is blocked with a clear message; no data is lost.

---

## 5. Automated test commands

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild test -project MoneyFlo.xcodeproj -scheme MoneyFlo \
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro Max'
```

Recommended suites:
- Unit: Money, BalanceEngine, BudgetEngine, LoanPlanner, ExchangeRateService, ReminderEngine.
- Rules/security: emulator tests covering non-member access, edit-own, third-member rejection, default-category immutability.
- UI smoke: household onboarding, quick entry, profile switching, budget reminder, loan plan.

---

## 6. Troubleshooting

| Symptom | Check |
|---------|-------|
| Firebase package won't resolve | Pin exact 11.15.0; Firebase 12+ requires Xcode 16.2+, 13+ requires 26.2+ |
| `xcodebuild` says Command Line Tools selected | `export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` |
| Device unavailable | Unlock, trust the Mac, enable Developer Mode; update Xcode for newer iOS devices |
| Firestore permission denied | Deploy `firestore.rules`; confirm both UIDs are in the household and the document has `ownerId` = the writer's UID |
| Third member could join | Rules or household membership logic is wrong; run the security-rules test suite |
| Rate fetch fails | Check network; use manual rate; verify only currency codes are sent |
| Notifications not shown | Check notification permission, the per-member reminder toggle, and that the crossing occurred in an active budget episode |
| Sync shows pending forever | Check connectivity, Firebase quota/billing state, and Firestore rules; pending writes remain queued locally |
| Free-tier limits reached | Do not enable billing automatically; surface the limit message; continue using cached data and queued writes |

---

## 7. References

- [spec.md](./spec.md) — feature requirements and success criteria
- [plan.md](./plan.md) — architecture and technical context
- [data-model.md](./data-model.md) — Firestore fields, validation, state transitions
- [contracts/exchange-rate-api.md](./contracts/exchange-rate-api.md) — rate provider contract
- [contracts/firestore-security-rules.md](./contracts/firestore-security-rules.md) — access-control contract
