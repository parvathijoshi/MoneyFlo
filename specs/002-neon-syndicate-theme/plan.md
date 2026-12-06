# Implementation Plan: Neon Syndicate Theme and Account-Linked Loan Payments

**Branch**: `002-neon-syndicate-theme` | **Date**: 2026-12-06 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/002-neon-syndicate-theme/spec.md`

## Summary

Add a per-member, instantly switchable theme system with two original identities: Blush (the existing pink look) and Neon Syndicate (matte black, gold, Miami neon, teal, poster/sticker styling, street-luxe PG-13 copy). The theme is stored on the member profile, overridden per device in UserDefaults, chosen during onboarding, editable in Settings, and applied to every screen and the widget. In the same pass, make the approved loan-payment change: a loan payment may link to an account, debits that account in its currency using a rate locked at save, appears in account activity, and is reversed/reapplied on edit/delete.

## Technical Context

**Language/Version**: Swift 5.0 (Xcode 26.2 toolchain), SwiftUI, iOS 17.0 deployment target

**Primary Dependencies**: Firebase Auth and Cloud Firestore 13.2.0; SwiftUI; WidgetKit; UserNotifications; existing `AppEnvironment` / `LedgerSession` architecture

**Storage**: Cloud Firestore for member profile theme and loan payments; `UserDefaults` for the per-device theme override and widget App Group mirror

**Testing**: XCTest unit tests in `MoneyFloTests`; XCUITest smoke tests in `MoneyFloUITests`; simulator screenshot QA for both themes

**Target Platform**: iPhone, iOS 17.0+; iPhone 15 Pro simulator (iOS 17.5) for validation; physical-device validation remains deferred

**Project Type**: Single native iOS application plus widget extension

**Performance Goals**: Theme switch visible in under 1 second; no financial recalculation on theme change; loan payment reconciliation immediate

**Constraints**: Offline-first; no financial data mutation from theming; WCAG AA contrast on dark surfaces; no GTA trademarks/assets; real currency codes preserved

**Scale/Scope**: Two members, one household, ~18 feature screens, 3 currencies, two themes

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

`.specify/memory/constitution.md` is still the unratified template, so there are no formal gates. This plan voluntarily applies the project's existing constraints: two-member privacy, owner-only mutation, cent-accurate money, offline resilience, no billing, and no third-party analytics. No violations.

## Project Structure

### Documentation (this feature)

```text
specs/002-neon-syndicate-theme/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
└── tasks.md (created by /speckit-tasks)
```

### Source Code (repository root)

```text
MoneyFlo/
├── Theme/
│   ├── Theme.swift                 # ThemeID, ThemePalette, static Theme facade, UIKit chrome
│   ├── ThemePalettes.swift         # Blush and Neon Syndicate token sets
│   └── ThemeCopy.swift             # Theme.copy(blush:neon:) voice helper
├── App/
│   ├── AppEnvironment.swift        # themeID, setTheme, applyThemePreference
│   ├── MoneyFloApp.swift           # apply saved theme at launch
│   └── RootView.swift              # force rebuild on theme change
├── Features/
│   ├── Auth/AuthFlowView.swift     # onboarding theme picker
│   ├── Settings/SettingsView.swift # theme picker + preview
│   └── ...                         # copy + color sweep across all screens
├── Models/
│   ├── Household.swift             # MemberProfile.themeID
│   └── Loan.swift                  # LoanPayment account/rate/adjustment fields
├── Services/
│   ├── AppEnvironment loan logic   # rate-locked account debit + reversal
│   └── ...
└── Widget/
    └── MoneyFloWidget              # read theme from App Group

MoneyFloTests/
├── ThemePreferenceTests.swift
└── LoanPaymentReconciliationTests.swift
```

**Structure Decision**: Reuse the existing single-app + widget layout. Introduce a small `Theme/` module and keep all theme access behind the existing `Theme.*` call sites so the visual sweep does not require rewriting every view's dependency graph.

## Implementation Approach

1. **Theme foundation**: Add `ThemeID`, `ThemePalette`, and two palettes. Convert `Theme` static properties into computed properties backed by `Theme.current`. Add a `Theme.copy(blush:neon:)` helper for tone-bearing copy.
2. **Preference plumbing**: Add `MemberProfile.themeID`, a per-UID `UserDefaults` override, `AppEnvironment.themeID` / `setTheme`, and launch/onboarding application. Force a root rebuild on change and reconfigure UIKit chrome.
3. **Theme picker**: Add preview cards to onboarding and Settings for Blush and Neon Syndicate.
4. **Visual and copy sweep**: Update every screen, component, chart, empty state, alert, and navigation title. Preserve neutral form labels and real currency codes; add the MF$ decorative mark only where it does not obscure the true currency.
5. **Widget**: Mirror the active theme into the App Group and reload widget timelines on change.
6. **Loan payment reconciliation**: Extend `LoanPayment` with linked-account amount, currency, locked rate, and adjustment ID. Lock the rate at save, create/reverse `AccountAdjustment` records, add payment history/edit/delete UI, show the linked debit in account activity, and guard account/loan deletion.
7. **Spec consistency**: The 001 spec and data-model already reflect the approved account-linked payment change; keep both artifacts aligned.
8. **Validation**: Unit-test theme fallback/precedence and loan reconciliation; screenshot every screen in both themes; verify financial values are unchanged by theme switches.

## Complexity Tracking

No constitution violations. The static-facade theme approach is deliberate: it keeps the 50+ existing `Theme.*` call sites intact while enabling instant switching, at the cost of one global mutable token set rather than a fully environment-driven palette.
