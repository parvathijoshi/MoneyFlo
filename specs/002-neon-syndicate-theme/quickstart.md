# Quickstart: Neon Syndicate Theme and Account-Linked Loan Payments

**Feature**: 002-neon-syndicate-theme
**Prerequisites**: Xcode with an iOS 17.5 simulator, the `MoneyFlo` scheme, and the existing Firebase configuration. Tests run with the project's existing `MoneyFloTests` and `MoneyFloUITests` targets.

## Build and run

```bash
xcodebuild -project MoneyFlo.xcodeproj -scheme MoneyFlo \
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
  -derivedDataPath .build build

xcrun simctl boot "iPhone 15 Pro" 2>/dev/null || true
xcrun simctl install booted .build/Build/Products/Debug-iphonesimulator/MoneyFlo.app
xcrun simctl launch booted com.parvathijoshi.moneyflo
```

## Scenario 1 — Switch themes and persist

1. Sign in and open More → Settings.
2. Choose **Neon Syndicate**. The app must switch immediately without restarting.
3. Relaunch the app. Neon Syndicate must still be active.
4. Choose **Blush**. The original pink look and playful copy must return.
5. Relaunch again; Blush must persist.

Expected: no restart, no financial values change, and the theme picker shows the current selection.

## Scenario 2 — Per-member isolation and device override

1. Sign in as member A on the simulator and choose Neon Syndicate.
2. Sign in as member B and choose Blush.
3. Sign back in as member A; Neon Syndicate must return.
4. (Two devices or two simulator sessions) Change member A's profile theme from the second session; the first device's local override must remain in effect.

Expected: the partner's choice never changes the current member's theme.

## Scenario 3 — Full copy and visual sweep

Open every tab and nested screen in Neon Syndicate:

- The Block (Home), Moves (Receipts), Budgets, The Empire (Net Worth), More
- Accounts/Stashes, Bills, Receivables, Loans, Goals/Stack Season, Summaries
- Settings, onboarding, quick entry, transfer, category management
- Empty states, over-budget alert, sync status, error alerts

Expected: no pink-only surfaces, no girlie-only tone-bearing copy, true currency codes preserved (CA$, INR, EUR), readable gold-on-black text, and the MF$ mark used only as a decorative flourish.

## Scenario 4 — Widget follows the theme

1. Add the MoneyFlo widget in Neon Syndicate.
2. Switch to Blush.
3. Wait one widget refresh (or foreground the app).
4. Confirm the widget reflects the new theme; no reinstall required.

## Scenario 5 — Linked loan payment in the same currency

1. Create an account in the household base currency and a loan.
2. Record a payment from the account.
3. Confirm the loan balance decreases and the account balance decreases by the same amount.
4. Open the account activity and confirm the loan payment appears there.
5. Confirm the payment does not appear in income, expense, budget, or summary totals.

## Scenario 6 — Cross-currency linked payment

1. Create an account in a different currency from the base currency.
2. Record a loan payment from that account.
3. Confirm the locked rate and both amounts are stored and displayed.
4. Confirm both balances reconcile to the cent.
5. Disable the network/rate service; attempt another cross-currency payment. Expected: a clear error and no save, never a silent 1:1 rate.

## Scenario 7 — Edit and delete reconciliation

1. Edit a linked payment's amount only. The old account effect is reversed and the new effect applied; the locked rate is reused.
2. Edit the account or date. A new rate is locked and both balances reconcile.
3. Delete the payment. Both the loan balance and the account balance return to their prior values.
4. Delete the loan with confirmation. All linked account debits are reversed and the payment history is removed.

## Scenario 8 — Failure and guard cases

- Try to delete an account with linked payments: deletion is blocked.
- Try a payment above the loan balance or dated in the future: rejected with a clear error.
- Turn budget reminders off: no banner and no local notification; the over-budget indicator remains.
- Force a Firestore listener error: a non-blocking sync banner/icon appears and saves are not blocked.

## Automated checks

```bash
xcodebuild test -project MoneyFlo.xcodeproj -scheme MoneyFlo \
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
  -derivedDataPath .build
```

At minimum, add and run:

- `MoneyFloTests/ThemePreferenceTests.swift` — fallback, precedence, persistence.
- `MoneyFloTests/LoanPaymentReconciliationTests.swift` — same/cross-currency debit, edit, delete, loan deletion reversal.
- `MoneyFloUITests/ThemeUITests.swift` — instant switch, onboarding selection, Settings selection.
