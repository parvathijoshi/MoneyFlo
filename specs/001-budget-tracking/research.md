# Research: Personal Budget Tracking (MoneyFlo)

**Date**: 2026-12-05
**Feature**: [spec.md](./spec.md)
**Plan**: [plan.md](./plan.md)

All technical unknowns from the plan's Technical Context are resolved below. No NEEDS CLARIFICATION items remain. The architecture reflects the final user decisions: exactly two household members, shared synced data, a free-tier cloud plan with no hosting bill, per-person budgets with a derived household view, and view-all/edit-own permissions.

---

## 1. Toolchain and physical-device testing

**Decision**: Build with the installed Xcode 15.4 (iOS 17.5 SDK, Swift 5.10) and set the deployment target to iOS 17.0. Validate on the iOS 17.5 simulator (iPhone 15 Pro Max is installed). Physical testing on the user's iPhone 18 Pro Max requires upgrading macOS and Xcode to versions that support that device's iOS; alternatively, a device running iOS 17.x can be used for now.

**Rationale**:
- Environment verified on 2026-12-05: macOS 14.5 (Darwin 23.5.0), Xcode 15.4 (15F31d), iOS 17.5 SDK, Swift 5.10.
- iOS 17 is the minimum for the modern SwiftUI/Observation APIs used by the app; SwiftData is not used.
- Xcode 15.4 cannot deploy to a device running a much newer iOS. `devicectl` currently lists "Parvathi's iPhone" (iPhone 12) as `unavailable`, so neither the connected device nor the iPhone 18 Pro Max is usable for physical testing until the environment is updated or the device is unlocked/paired.
- A free Apple developer account is sufficient for personal-device builds and local notifications; provisioning profiles expire weekly and require reinstall.

**Alternatives considered**:
- Keep the SwiftUI-only simulator flow for all development and delay device validation until the toolchain is updated. Accepted as the interim plan.
- Build with a newer Xcode on another Mac/CI and install via free provisioning on the iPhone 18 Pro Max. Viable, no code changes.
- Target iOS 18+ APIs: requires Xcode 16+, not installed; unnecessary for the selected APIs.

**Device-testing prerequisite** (also in quickstart):
1. Upgrade macOS and install an Xcode version supporting the iPhone 18 Pro Max's iOS release.
2. Sign in with an Apple ID for free provisioning (or a paid account for longer-lived builds).
3. Enable Developer Mode on the iPhone, connect and trust the Mac, and select the device as the run destination.
4. Until then, validate on the simulator with two simulated member sessions.

---

## 2. Sync backend

**Decision**: Use the free-tier cloud plan the user selected: **Firebase Authentication + Cloud Firestore on the Spark plan**. The app reads and writes only the household's Firestore data; Firestore's built-in offline persistence handles caching and queued writes. No Cloud Functions, no Cloud Storage, no paid hosting, and no billing enabled.

**Rationale**:
- The user chose the free Firebase plan and does not want hosting costs. Spark requires no payment method and provides 50K document reads/day, 20K writes/day, 20K deletes/day, 1 GiB storage, and 10 GiB/month egress (verified on Firebase's pricing page on 2026-12-05). Two members with one household are far below these limits under the planned query design.
- Firestore offers real-time listeners, offline persistence, and security rules, which cover sync, offline behavior, and owner-only edits without a custom server.
- CloudKit sharing would require a paid Apple Developer Program membership, which the user rejected by choosing Firebase. A local-only design cannot satisfy automatic cross-phone availability. Supabase/Realtime Database were considered but add different trade-offs without a decisive advantage.

**Accepted trade-off**: financial data is stored in a third-party cloud (Google Firebase), accessible only to the two authenticated household accounts through security rules. The spec explicitly allows this free-tier cloud storage and prohibits any other sharing or analytics.

**Alternatives considered**:
- CloudKit shared database: best privacy/Apple integration, but requires a paid Apple Developer Program and would force a different persistence stack. Rejected on cost/choice.
- Firebase Realtime Database on Spark (1 GiB storage, 10 GiB/month download): viable and potentially cheaper for streaming listeners, but weaker querying/filtering and less natural for the summary/date-range needs. Firestore chosen.
- Supabase free tier: pauses after inactivity and adds a Postgres-oriented SDK without an advantage for two iOS users.
- Local-only with export/import: free and private but fails the "available anytime on the other phone" requirement.
- Custom backend: violates the no-hosting-cost constraint.

---

## 3. Firebase SDK version compatibility

**Decision**: Pin the Firebase Apple SDK to **11.15.0** (the final 11.x release) via Swift Package Manager.

**Rationale**:
- Verified release notes: Firebase 12.x requires Swift 6.0 toolchain / Xcode 16.2+ (and from 12.15, Xcode 16.3+); Firebase 13.x requires Swift tools 6.2.1 / Xcode 26.2+.
- The installed Xcode 15.4 cannot resolve Firebase 12+ packages. Firebase 11.15.0 supports Xcode 15.3+ and provides Firebase Authentication and Cloud Firestore, which is all this app needs.
- Firebase 11.15.0 includes offline persistence, Codable-friendly APIs, and security-rule compatibility.

**Alternatives considered**:
- Use Firebase 12/13 and upgrade Xcode: blocked by macOS 14.5 and the current toolchain.
- Use CocoaPods: adds a package manager and does not change the SDK version constraint.
- Use raw REST calls to Firestore: loses offline persistence, listeners, and Auth integration.

**Upgrade path**: when the machine is upgraded for the iPhone 18 Pro Max, the Firebase SDK can be advanced with the Xcode upgrade; the repository abstraction limits the blast radius.

---

## 4. Authentication and the two-member household

**Decision**: Use **Firebase Authentication with email/password** for the two member accounts. The first member creates the household; the second member joins with a single-use invite bound to the second member's email. A third account is rejected. The household document stores exactly two member UIDs. Profile switching in the app is a view filter, never an authentication impersonation.

**Rationale**: Email/password Auth is free on Spark and avoids Apple "Sign in with Apple" entitlements (which would require a paid Apple Developer Program for the capability). It gives each member a stable UID for ownership and security rules. Binding the invite to an email plus a single-use flag prevents a leaked code from adding a third member; the rules and the household document enforce the two-member cap.

**Onboarding flow**:
1. Member A signs up / signs in, creates the household, chooses the household base currency, and seeds default categories.
2. Member A creates an invite for Member B's email; a single-use code is stored in a household invite document.
3. Member B signs up / signs in with that email, enters the code, and joins; the operation adds B's UID to the household and marks the invite used in one batch.
4. Any later join attempt fails because the household already has two members and the invite is used.

**Alternatives considered**:
- Shared credentials for both members: destroys attribution and edit-own.
- Anonymous Auth: no stable identity or email-bound invite.
- Sign in with Apple: requires an Apple capability tied to a paid developer program; not chosen.
- Admin-provisioned accounts: workable for a personal app but poor onboarding; the invite flow is user-friendly and stays within Spark (no Cloud Functions).

---

## 5. Firestore data model and offline behavior

**Decision**: Use a single household document with subcollections for all shared entities. Every user-created document carries `ownerId` (the creator's UID) and timestamps. Firestore runs with default offline persistence enabled; the UI subscribes to a small set of active listeners and paginates history on demand.

**Rationale**: Subcollections under the household make security rules straightforward (all data is scoped to one household) and allow queries per entity type and date. Offline persistence is built into the Firestore SDK and covers the spec's offline requirements, including queued writes.

**Collection sketch** (details in [data-model.md](./data-model.md)):
```text
households/{householdId}
├── memberUids: [uid, uid]
├── baseCurrency: "CAD"
├── invite: { email, code, active, createdBy }
├── members/{uid}: displayName, preferences, manualRateOverrides
├── accounts/{accountId}
├── categories/{categoryId}
├── transactions/{transactionId}
├── transfers/{transferId}
├── budgets/{budgetId}          # doc id encodes owner+category+month
├── savingsGoals/{goalId}
│   └── contributions/{contributionId}
└── loans/{loanId}
    └── payments/{paymentId}
```

**Offline behavior**:
- Firestore persistent cache serves reads and accepts writes while offline; pending writes are surfaced with a sync-status indicator.
- Writes queue and replay when connectivity returns.
- Conflicts resolve last-write-wins per document. Because only the creator can edit a document, cross-member conflicts are prevented; same-account multi-device conflicts are rare and bounded.
- The app never deletes local cached data on a transient network failure.

**Alternatives considered**: SwiftData + custom sync engine (large, error-prone, and unnecessary); Firestore with network-only writes (fails offline); mirroring everything into a local SQLite database (double storage and reconciliation complexity).

---

## 6. Free-tier quotas and query strategy

**Verified Spark limits (2026-12-05)**: 50,000 document reads/day, 20,000 writes/day, 20,000 deletes/day, 1 GiB stored, 10 GiB/month network egress.

**Decision**: Keep listeners narrow and history lazy:
- Permanent listeners: household document, member documents, accounts, categories, current-month budgets, and the current month's transactions (plus any open month view).
- History and multi-month summaries: one-shot paginated queries by date range when the user opens a month or report; cache results in Firestore's local cache. Avoid real-time listeners on the full transaction collection.
- Dashboard budget/balance figures derive from the current-month listener plus account documents.
- Writes are one document per entry; two members' normal volume is orders of magnitude below the daily write quota.
- No Cloud Functions or aggregation jobs. Client-side aggregation for summaries; monthly aggregates may be computed in memory from the fetched range.

**Rationale**: Initial sync of ~10,000 transactions is ~10,000 reads per device, which fits within a day's 50K reads; subsequent launches mostly read from cache and only resync changed documents on active listeners. Narrow listeners prevent read amplification.

**Usage modeling**: seed 10,000 transactions and simulate two members opening the app, browsing current and historical months, and editing; assert the daily read/write counts stay within Spark quotas (SC-026).

**Alternatives considered**: Listen to the entire transactions collection (simple but violates free-tier headroom); denormalized aggregate documents updated on every write (write amplification and contention); Cloud Functions aggregation (requires Blaze billing).

---

## 7. Security rules and view-all/edit-own

**Decision**: Enforce access in `firestore.rules`:
- Household and subcollections: read allowed only when `request.auth.uid` is in the household's `memberUids`.
- Create: allowed for a household member with `ownerId == request.auth.uid` (and a server timestamp).
- Update/delete: allowed only when the existing document's `ownerId == request.auth.uid`.
- Household join: a second, email-bound, single-use invite allows exactly one update that appends the new UID and marks the invite used; once `memberUids` has two entries, no further joins.
- Default categories and household base currency: updates restricted; default categories cannot be edited/deleted; base currency cannot change once activity exists (app-enforced plus rules where feasible).
- Referential-deletion guards (category/account in use) are enforced in the app before delete because Firestore rules cannot query references; the delete itself remains owner-only.

**Rationale**: Server-side rules meet FR-005 and FR-011 independent of the UI, and make the two-member cap real rather than cosmetic. UI hiding remains for usability.

**Testing**: Firebase Emulator Suite or rules-unit-testing to verify non-owner edit/delete rejection and third-member rejection. Exact rule syntax is in [contracts/firestore-security-rules.md](./contracts/firestore-security-rules.md).

**Alternatives considered**: UI-only enforcement (bypassable); custom claims via Admin SDK (requires a server/Blaze); App Check (helps against abuse but does not implement ownership).

---

## 8. Money representation in Firestore

**Decision**: Store all monetary amounts as **integer minor units** (cents) in `Int64` fields (for example `amountMinor`, `openingBalanceMinor`, `limitMinor`, `balanceMinor`). Store exchange rates as **decimal strings** and parse them into `Decimal`. In the app, compute with `Decimal`, convert to/from minor units at the repository boundary, and round conversions half-up to the cent.

**Rationale**: Firestore stores numbers as IEEE-754 doubles; `Decimal` cannot be persisted directly without precision loss. All three supported currencies use two decimal places, so integer cents are exact and safe. Aggregate sums remain exact integers until converted for display. Rates need more digits than cents, so strings preserve precision.

**Alternatives considered**: Firestore `Double` amounts (rounding errors violate cent-accuracy criteria); storing Decimal as strings for amounts (works but makes ordering/aggregation clunky); integer rates scaled by 1e8 (viable but harder to debug; strings are simpler).

**Rules**: Convert at the boundary; never sum `Double`; display with currency-specific formatting; base-currency amounts (`baseAmountMinor`) are derived at entry and stored.

---

## 9. UI framework

**Decision**: SwiftUI with `@Observable` app state, `NavigationStack`, and `TabView`. Swift Charts for monthly trends and category breakdowns.

**Rationale**: Native iOS target, iOS 17 baseline, rapid development, clean integration with async Firestore listeners, and easy unit-test separation for domain logic.

**Alternatives considered**: UIKit (more boilerplate); cross-platform frameworks (extra dependencies; violates native iOS direction).

---

## 10. Exchange rates

**Decision**: Use the Frankfurter API (ECB reference rates) over HTTPS, behind an `ExchangeRateProviding` protocol. Endpoint pattern: `https://api.frankfurter.app/latest?from=CAD&to=INR,EUR` (responds with a 301 to `api.frankfurter.dev`; `URLSession` follows redirects). Cache the latest rates locally with their effective date; manual overrides are per member. On failure/offline, use the last-known rate marked as stale, or prompt for a manual rate.

**Verification (2026-12-05)**:
`GET https://api.frankfurter.app/latest?from=CAD&to=INR,EUR` returned
`{"amount":1.0,"base":"CAD","date":"2026-12-04","rates":{"EUR":0.64885,"INR":65.164}}`.
No API key; requests contain only currency codes, satisfying privacy requirements.

**Rationale**: Free, keyless, ECB-backed, stable, and covers exactly INR/CAD/EUR. Update cadence is one reference set per working day, appropriate for personal budgeting.

**Alternatives considered**: `open.er-api.com` (works; requires attribution review; keep as a fallback candidate), `exchangerate.host` (redirects/requires a key in its current form), bundled rates (stale; rejected by the user), multi-provider failover (unnecessary complexity for v1).

**Behavior**: Fetch when a cross-currency entry needs a rate, when a display currency is switched, or when cached rates are older than one day; throttle calls. Store rate source/timestamp. A rate outage never blocks recording because manual entry is always available.

---

## 11. Locked rates and transfers

**Decision**: At save, store the conversion rate, its source, and timestamp on the transaction/transfer, plus the derived base-currency amount for transactions. Cross-currency transfers store source and destination amounts and rates; the member can review/override the computed destination amount. Same-currency transfers use 1:1. Amount/category-only edits retain the locked rate; changing the account, date, or explicitly refreshing the rate re-locks.

**Rationale**: Implements the user's locked-rate choice and keeps historical budgets stable. Storing derived base amounts avoids re-rounding on read.

**Alternatives considered**: Revalue history at latest rates (violates the locked-rate decision); store only rates and recompute (risks rounding drift).

---

## 12. Per-person budgets and reminders

**Decision**:
- A budget document belongs to one member and one expense category for one month. Its doc ID encodes `ownerId + categoryId + month` to enforce uniqueness.
- Personal spending counts only expense transactions whose `ownerId` matches the budget owner.
- The Household view is derived in the client by summing both members' budgets, spending, and overspend per category; no household budget document is stored.
- Each device tracks reminder episodes locally per budget. A crossing from within budget to over budget issues one in-app reminder and, when authorized, one iOS local notification. Episode state resets when spending returns within budget. Changes that trigger a crossing on this device notify here; the partner's phone reflects the over-budget state after sync but receives no push.
- Authorization is requested when the member enables reminders or first triggers a crossing; denial falls back to in-app only and never blocks saving. Notification content includes only category and base-currency figures.

**Rationale**: Satisfies per-person budgets, household totals, duplicate suppression, and local notification constraints without requiring push entitlements.

**Alternatives considered**: Household-level budgets (rejected by user: per-person chosen); reminding on every over-budget entry (spammy); cross-device push via FCM/APNs (requires paid Apple push entitlement).

---

## 13. Loan payoff planner

**Decision**: `LoanPlanner` is a pure Decimal domain service:
- Monthly rate `i = annualRate / 12`.
- Required monthly payment to close balance `P` in `n` months: `m = P × i / (1 − (1 + i)^(−n))`; `m = P / n` when `i = 0`. Round each loan's payment up to the cent and sum for the selected scope (Me, Partner, Household).
- Projection from a planned monthly contribution: simulate months; accrue interest on each active loan; apply payment to the highest-interest loan first (avalanche), then the next. Stop when all balances reach zero. If the contribution does not exceed monthly interest, report that the debt never pays off and show the minimum needed to reduce principal.
- Loan payments (owner-only) reduce the stored balance; the app does not auto-accrue interest on recorded balances. Payments cannot exceed the balance or be future-dated. Target dates must be at least one full month out.
- Plans are derived per selected scope; no plan document is stored.

**Rationale**: Matches the user's choices (multiple loans, optional rates, tracker-only payments), the spec example (1,200 at 12% over 12 months ⇒ ~106.62), and keeps historical balances under the owner's control.

**Alternatives considered**: Simple division ignoring interest (rejected); snowball/custom allocation (out of scope); automatic interest accrual (turns the tracker into a loan-servicing system and drifts from statements).

---

## 14. Summaries, performance, and quota-aware reporting

**Decision**: Fetch transactions for the selected scope/month or month range with Firestore date-range queries, aggregate in memory using integer minor units, and render with Swift Charts. Cache fetched ranges locally; do not open permanent listeners on historical data. Use pagination for transaction history.

**Rationale**: Keeps reads within Spark quotas while meeting the 2-second summary target for 10,000 total transactions by limiting each query to the selected range. Firestore's local cache absorbs repeated views.

**Alternatives considered**: Real-time listeners on all transactions (read amplification); server-side aggregation via Cloud Functions (Blaze billing); precomputed aggregate documents (write contention and added complexity).

---

## 15. Privacy and local security

**Decision**: No analytics, advertising, or third-party SDKs. Firebase is the only external service storing data, and rules restrict it to the two authenticated members. Currency identifiers only are sent to Frankfurter. Notification content excludes transaction descriptions, account names, and other financial details. Financial data remains in the household's Firestore project; local cache is protected by iOS app sandboxing/Data Protection.

**Rationale**: Implements the spec's privacy requirements and the user's cost constraint. The Firebase trade-off is explicit and accepted.

**Alternatives considered**: Local-only (no sync); CloudKit (paid Apple membership); end-to-end encryption with a custom key server (no free hosting and far more complexity; out of scope).

---

## 16. Testing strategy

**Decision**:
- XCTest unit tests for `Money`, `BalanceEngine`, `BudgetEngine`, `LoanPlanner`, `ExchangeRateService` (stubbed provider), and `ReminderEngine` (episode transitions).
- Repository protocol with in-memory fake for AI-free, deterministic tests of sync-facing code.
- Firebase Emulator Suite for auth/household joins and security-rule tests when available; otherwise use a dedicated development Firebase project with test accounts and rules.
- XCUITest smoke flows: household onboarding, quick entry, profile switch, budget reminder, loan plan.
- Two-session simulator validation (two app installs signed in as different accounts) and manual physical-device validation once the toolchain supports it.
- Performance/usage tests with 10,000 seeded transactions to verify SC-011 and SC-026.

**Rationale**: Keeps critical math and permission logic testable without relying on network or Firebase, while still validating the real security rules.

**Alternatives considered**: Swift Testing (requires Xcode 16+); UI-only testing (too slow, misses money math); live two-device testing as the only validation (expensive and non-deterministic).

---

## 17. Resolved unknowns

| Unknown | Resolution |
|---------|------------|
| Sync backend | Firebase Authentication + Cloud Firestore, free Spark plan |
| Firebase SDK/Xcode compatibility | Pin 11.15.0; 12+ requires Xcode 16.2+, 13+ requires Xcode 26.2+ |
| Household/auth model | Email/password accounts, single-use email-bound invite, exactly two members |
| Permissions | View-all/edit-own enforced by Firestore rules + UI |
| Offline behavior | Firestore persistent cache, queued writes, last-write-wins |
| Free-tier strategy | Narrow listeners, lazy paginated history, client aggregation |
| Money representation | Integer minor units + decimal-string rates |
| Exchange rates | Frankfurter (ECB), cached, manual per-member overrides |
| Budget model | Per-person budget docs; household totals derived |
| Reminders | Local in-app + iOS local notification on the triggering device |
| Loan math | Amortization + avalanche projection in Decimal |
| UI | SwiftUI + Swift Charts |
| Testing | XCTest/XCUITest, fakes, rules tests, 10K seed data |
| Device testing | Simulator now; newer Xcode/macOS required for iPhone 18 Pro Max |

No `NEEDS CLARIFICATION` items remain.
