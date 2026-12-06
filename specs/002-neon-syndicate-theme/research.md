# Research: Neon Syndicate Theme and Account-Linked Loan Payments

**Date**: 2026-12-06

## Decision: Dynamic theme architecture

**Chosen**: Keep the existing `Theme` static facade, but back every token with `Theme.current` — a mutable `ThemePalette` set by the app. On theme change, update `Theme.current`, reconfigure UIKit chrome, and force a root rebuild via `.id(themeID)`.

**Rationale**: More than 50 SwiftUI files call `Theme.primary`, `Theme.card`, `Theme.backgroundGradient`, and similar static properties. Replacing every call site with an environment-injected palette would be a large, risky diff with no user-visible benefit. The facade preserves call sites while allowing an instant, whole-app switch.

**Alternatives considered**:
- Environment-based `ThemePalette` injected through a custom EnvironmentKey: cleanest SwiftUI, but requires touching every view and every nested component.
- Two parallel view trees (one per theme): doubles maintenance and risks divergence.
- Asset-catalog color sets driven by trait/environment: cannot represent per-member overrides cleanly and still requires copy changes.

## Decision: Theme copy strategy

**Chosen**: A `Theme.copy(blush:neon:)` helper for tone-bearing strings, with both variants inline at the call site. Neutral labels stay as literals.

**Rationale**: Most user-facing strings are neutral (Cancel, Save, Amount, Date, Account, Category) and should not change. The tone-bearing subset is scattered across screens; inline pairs keep context and make review easy. A central dictionary would add indirection for little gain in a two-theme app.

**Alternatives considered**:
- Full localization-style string catalog: premature for one language and two themes.
- Global string replacements in a separate pass: hard to review and prone to missing context.

## Decision: Preference persistence and precedence

**Chosen**: `MemberProfile.themeID` (optional, Codable) syncs through Firestore. A per-member `UserDefaults` value acts as the device override. Resolution order: device override → profile theme → Blush.

**Rationale**: Matches the approved "per signed-in member with a local override" decision; works offline; a new device immediately has the member's profile preference. Keeps theme metadata non-financial.

**Alternatives considered**:
- Profile-only: a second phone would override the first phone's choice on sync.
- Device-only: a replacement phone would lose the member's preference.

## Decision: Widget theming

**Chosen**: Mirror the active `ThemeID` into the shared App Group `UserDefaults` used by the widget; call `WidgetCenter.shared.reloadTimelines` when the theme changes.

**Rationale**: The widget target cannot read the app's local UserDefaults or Firestore session; the App Group is the existing shared channel. Widget updates may lag one refresh cycle, which is acceptable.

## Decision: Currency presentation

**Chosen**: Keep the true ISO currency code and amount; render them with gold/neon treatment in Neon Syndicate and add an MF$ decorative mark only as a secondary flourish.

**Rationale**: Financial accuracy is non-negotiable; a fictional G$ prefix would misrepresent CAD/INR/EUR amounts. This preserves trust while delivering the requested GTA-style currency flavor.

## Decision: Account-linked loan payment reconciliation

**Chosen**: Extend `LoanPayment` with `accountId`, `accountAmountMinor`, `accountCurrency`, `lockedRate`, rate metadata, and `adjustmentId`. Lock the base→account rate at save using `ExchangeRateService`; write a matching `AccountAdjustment`; reverse/reapply on edit/delete; show the adjustment in account activity and the payment in loan history.

**Rationale**: Reuses the existing non-income adjustment mechanism, keeps budgets/summaries clean, and makes both balances reconcilable to the cent. The locked rate follows the existing transaction/transfer convention.

**Alternatives considered**:
- A transfer between an account and a synthetic loan account: adds a fake account and pollutes transfers.
- An expense transaction: would count against budgets, violating the approved rule.
- A direct balance mutation without an adjustment record: no audit trail and impossible to reverse reliably.

## Decision: Rollout and validation

**Chosen**: One compiler-guided sweep for colors plus a screen-by-screen copy pass, then screenshot QA of every screen in both themes. Fix the spec-conflict behaviors before the visual sweep.

**Rationale**: Half-themed screens are visibly broken; the static facade makes the color sweep low-risk. Screenshot QA catches contrast and copy misses that unit tests cannot.
