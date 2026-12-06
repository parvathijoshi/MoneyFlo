# Feature Specification: Neon Syndicate Theme and Account-Linked Loan Payments

**Feature Branch**: `002-neon-syndicate-theme`

**Created**: 2026-12-06

**Status**: Draft

**Input**: User description: "Add a second, switchable visual theme called Neon Syndicate alongside the current pink Blush theme. The theme is selected per signed-in member, synced to the member profile, with a device-local override that wins on that phone. New members choose during onboarding; existing members default to Blush. Every screen's tone-of-voice copy changes with the theme, while neutral form labels stay unchanged. Neon Syndicate is original GTA-6-inspired styling: matte black, gold, Miami neon, teal, poster/sticker blocks and stencil accents. Real currency codes are preserved and rendered with gold treatment, never replaced with fictional G$. The widget follows the active theme; alternate app icons are deferred. Theme switching is instant, persisted locally and in the cloud, and never changes financial data. Also: when a loan payment is linked to an account, the payment debits that account and appears in its activity, converting base-currency amounts to the account currency at a locked rate when currencies differ."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Choose and keep my own theme (Priority: P1)

As a household member, I want to choose Blush or Neon Syndicate on my own phone and have that choice remembered, so the app feels personal to me without changing what my partner sees.

**Why this priority**: A theme that is not personal or not remembered is only a skin. Per-member selection and persistence are the foundation of the feature.

**Independent Test**: Sign in as one member, switch to Neon Syndicate, relaunch the app, and confirm the choice persists. Sign in as the other member on a second device and confirm they see their own theme. Change the first member's profile theme from another device and confirm the local override still wins on the first phone.

**Acceptance Scenarios**:

1. **Given** a member has not chosen a theme, **When** they complete onboarding, **Then** they can pick Blush or Neon Syndicate with a live preview and the chosen theme is applied immediately.
2. **Given** an existing member who has never chosen a theme, **When** they open the app after this feature ships, **Then** they see Blush.
3. **Given** a signed-in member, **When** they choose the other theme in Settings, **Then** the app switches instantly without restarting and remembers the choice after relaunch.
4. **Given** a member has a device-local override, **When** their profile theme changes from another device, **Then** the local override remains in effect on that phone.
5. **Given** two members with different theme choices, **When** each signs in on their own phone, **Then** each sees their own theme and the partner's choice never changes it.
6. **Given** a theme change, **When** any account, transaction, transfer, budget, goal, loan, bill, receivable, or summary is inspected, **Then** every stored and displayed value is unchanged.

---

### User Story 2 - Feel the theme everywhere (Priority: P1)

As a member using Neon Syndicate, I want every screen, label, empty state, notification, and the widget to match the black-and-gold street-luxe vibe, so the app never feels half-themed.

**Why this priority**: A theme that only recolors the dashboard looks broken. Visual and verbal consistency is what makes the second theme credible.

**Independent Test**: Walk every screen and state in Neon Syndicate — dashboard, moves, budgets, summaries, loans, goals, accounts, bills, receivables, net worth, more, settings, onboarding, quick entry, transfer, empty states, alerts, and the widget — and confirm no pink-only surfaces, girlie-only wording, or unreadable gold-on-black text remain.

**Acceptance Scenarios**:

1. **Given** Neon Syndicate is active, **When** any screen opens, **Then** its background, cards, controls, charts, tab bar, and navigation bar use the Neon Syndicate palette.
2. **Given** Neon Syndicate is active, **When** a tone-bearing label appears, **Then** it uses the street-luxe voice (for example "What's good", "Stacked", "Burned", "Stack Season", "The Empire", "The Crib") while neutral form labels such as Amount, Date, Account, Category, Cancel, and Save remain unchanged.
3. **Given** Blush is active, **When** the app opens, **Then** the existing pink visual identity and playful copy are preserved.
4. **Given** Neon Syndicate is active, **When** any amount is displayed, **Then** the true currency (CA$, INR, or EUR) is still shown; a decorative MF$ mark may accompany it but must never replace the true currency.
5. **Given** Neon Syndicate text on its dark surfaces, **When** contrast is measured, **Then** body and primary text meet WCAG AA and large headings remain legible.
6. **Given** the widget is on the home screen, **When** the active theme changes, **Then** the widget reflects the new theme without requiring a reinstall.
7. **Given** Neon Syndicate, **When** a chart, progress bar, or budget alert appears, **Then** the neon accent and teal highlight are used consistently rather than Blush pink.

---

### User Story 3 - Pay a loan from a real account (Priority: P2)

As a loan owner, I want to record a loan payment from one of my accounts so the loan balance and the account balance stay in sync.

**Why this priority**: The current planning-only rule makes loan payments invisible in real cash. Linking a payment to an account keeps the plan honest without changing budgets or spending.

**Independent Test**: Create a loan and an account, record a payment from the account, and confirm the loan balance and account balance both drop by the right amount. Repeat with accounts in different currencies. Edit the payment, change accounts, and delete it; confirm both balances reconcile after each step.

**Acceptance Scenarios**:

1. **Given** an owned loan and an owned account, **When** the owner records a payment with that account selected, **Then** the loan's outstanding balance decreases and the account's balance decreases by the same payment value in the account's currency.
2. **Given** a loan in the base currency and an account in another currency, **When** the owner records a payment, **Then** the account debit uses a rate locked at save, and both the base-currency payment amount and the account-currency debit are recorded and shown.
3. **Given** a linked payment, **When** the account's activity is viewed, **Then** the payment appears as a loan payment, is excluded from income, expenses, budgets, and summaries, and explains the balance change.
4. **Given** a linked payment, **When** the owner edits its amount, date, or account, **Then** the old account effect is reversed and the new effect is applied, with a new locked rate if the account or date changes.
5. **Given** a linked payment, **When** the owner deletes it, **Then** the loan balance and the account balance are both restored exactly.
6. **Given** a payment not linked to an account, **When** it is saved, **Then** it behaves as a planning-only payment and no account balance changes.
7. **Given** an account that has linked loan payments, **When** the owner tries to delete the account, **Then** deletion is blocked until those payments are reassigned or deleted.
8. **Given** a loan with linked payments, **When** the owner deletes the loan with confirmation, **Then** the linked account debits are reversed before the history is removed.

---

### User Story 4 - Stay correct when offline or switching devices (Priority: P3)

As a member, I want theme and payment changes to survive poor connectivity and device switches without losing data or showing the wrong theme.

**Why this priority**: Theme errors are cosmetic, but payment errors are financial. Both need graceful offline behavior.

**Independent Test**: Switch themes and record a linked loan payment while offline, relaunch, restore connectivity, and verify the theme and both balances reconcile.

**Acceptance Scenarios**:

1. **Given** an offline theme change, **When** the member relaunches offline, **Then** the local choice is still applied.
2. **Given** an offline linked loan payment, **When** connectivity returns, **Then** the payment and its account debit sync without duplication or loss.
3. **Given** a member profile with a missing or unknown theme value, **When** the app opens, **Then** Blush is used and the profile is repaired on the next save.

### Edge Cases

- What happens when a member changes the theme while a form is open? The open form keeps its entered values; the theme applies on the next screen render.
- What happens when the exchange rate needed for a cross-currency loan payment is unavailable? Saving is blocked with a clear message; the app must never silently use a 1:1 rate.
- What happens when a loan payment's linked account is in the household base currency? The account debit equals the payment amount.
- What happens when a payment is edited to a different account? The first account debit is reversed and the second is applied in one confirmed operation.
- What happens when a payment amount changes but the account and date do not? The original locked rate is reused; only the amounts change.
- What happens when a loan is fully paid off? The loan remains viewable as paid off and the linked account history remains intact.
- What happens when the theme preference is unknown in the cloud? The device-local override wins; otherwise Blush is used.
- What happens when the widget cannot read the theme immediately? It keeps the last-known theme and updates on the next refresh; it must not show a broken or partially themed state.
- What happens when a member switches to Neon Syndicate and back? All financial data, navigation state, and saved drafts are unaffected.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: System MUST provide exactly two themes in this version: Blush (the existing pink theme) and Neon Syndicate (black, gold, Miami neon, teal, poster/sticker styling).
- **FR-002**: Members MUST be able to choose a theme per signed-in member; the choice MUST be stored in that member's profile and MUST NOT affect the partner's theme.
- **FR-003**: Each device MUST store a device-local theme override that wins over the synced profile value for that member on that device.
- **FR-004**: New members MUST be able to choose a theme during onboarding with a live preview; the default MUST be Blush.
- **FR-005**: Existing members with no stored theme MUST see Blush after the feature ships.
- **FR-006**: Theme changes MUST apply instantly without an app restart.
- **FR-007**: System MUST apply the active theme to every screen, component, chart, alert, tab bar, navigation bar, notification presentation, and the widget.
- **FR-008**: Tone-bearing copy MUST change with the theme across all screens; neutral form labels MUST remain stable and unambiguous.
- **FR-009**: Neon Syndicate MUST use matte black, gold, Miami neon, and teal accents consistently, with poster/sticker blocks and stencil-style accents.
- **FR-010**: Every displayed amount MUST keep its true currency identifier (CA$, INR, EUR); decorative MF$ marks MUST NOT replace or alter the true currency.
- **FR-011**: Neon Syndicate text MUST meet WCAG AA contrast on its surfaces, and both themes MUST remain usable with Dynamic Type.
- **FR-012**: Theme changes MUST NOT alter any financial value, account balance, transaction, transfer, budget, goal, loan, bill, receivable, or summary.
- **FR-013**: The theme preference MUST persist offline and sync when connectivity returns; the device-local override MUST be restored on relaunch.
- **FR-014**: The widget MUST reflect the active member's theme on its next refresh without a reinstall.
- **FR-015**: A loan payment MAY be linked to one account owned by the household; when linked, the payment MUST reduce the loan balance and debit that account in the account's currency.
- **FR-016**: For a linked payment in a different currency from the loan's base currency, System MUST convert the payment using a rate locked at save, record both the base-currency amount and the account-currency debit, and display both.
- **FR-017**: A linked loan payment MUST appear in the account's balance and activity as a loan payment, and MUST NOT count as income, expense, category spending, or budget usage.
- **FR-018**: Editing a linked payment MUST reverse the previous account effect and apply the new one; changing the account or date MUST lock a new rate, while amount-only or note-only edits MUST reuse the existing locked rate.
- **FR-019**: Deleting a linked payment MUST restore both the loan balance and the account balance exactly.
- **FR-020**: An account referenced by a linked loan payment MUST NOT be deletable until those payments are reassigned or deleted.
- **FR-021**: Deleting a loan with linked payments MUST require explicit confirmation and MUST reverse all linked account debits before removing the loan and its payment history.
- **FR-022**: Loan payment validation MUST require an amount greater than zero, a date not in the future, an existing account when linked, and an amount not exceeding the outstanding loan balance.
- **FR-023**: When a required exchange rate is unavailable, System MUST block the save with a clear user-facing message and MUST NOT fall back to a silent 1:1 conversion.
- **FR-024**: An unknown or missing theme value MUST fall back to Blush without blocking the member from using the app.
- **FR-025**: All Neon Syndicate visuals and wording MUST be original; no GTA trademarks, logos, copied artwork, or copied lines may be used.
- **FR-026**: Neutral words such as Cancel, Save, Amount, Date, Account, Category, and Note MUST stay understandable across both themes.

### Key Entities *(include if feature involves data)*

- **Theme Preference**: A member's chosen theme, stored on the member profile and optionally overridden on a specific device. Attributes: theme identifier, member reference, last-updated time, device override flag.
- **Theme**: A named visual and verbal identity. Blush is the existing pink theme; Neon Syndicate is the black/gold/neon theme with its own copy voice.
- **Linked Loan Payment**: A loan payment that may reference an account, a base-currency payment amount, a locked conversion rate, and an account-currency debit. It reduces the loan balance and, when linked, the account balance.
- **Account Activity Entry**: A visible, non-income, non-expense record of a linked loan payment on an account. It explains the balance change and is excluded from budgets and summaries.
- **Device Theme Override**: A per-member, per-device preference that takes precedence over the synced profile theme.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A member can switch themes from Settings in one action, and the visible change completes in under 1 second.
- **SC-002**: 100% of screens and widgets show the active theme; no pink-only surfaces or girlie-only tone-bearing copy remain in Neon Syndicate.
- **SC-003**: Two members with different theme choices each see their own theme on their own phone in 100% of launches.
- **SC-004**: A theme choice survives relaunch and offline use in 100% of tested cases.
- **SC-005**: Switching themes produces zero changes to any stored or displayed financial value.
- **SC-006**: Neon Syndicate body and primary text meet WCAG AA contrast in 100% of measured screens.
- **SC-007**: 100% of displayed amounts retain their true currency identifier across both themes.
- **SC-008**: The widget reflects a theme change on its next refresh within 5 seconds.
- **SC-009**: A linked loan payment reconciles both the loan balance and the account balance to the cent in 100% of tested cases.
- **SC-010**: Cross-currency linked payments reconcile exactly using the stored locked rate in 100% of tested cases.
- **SC-011**: Editing or deleting a linked payment leaves both balances exactly equal to the expected values in 100% of tested cases.
- **SC-012**: Linked loan payments appear zero times in income, expense, budget, and spending-summary totals.
- **SC-013**: A new member can pick a theme during onboarding in under 30 seconds.
- **SC-014**: Existing members see Blush by default on first launch after the feature ships.

## Assumptions

- The household has the same two-member structure as the existing product; themes are personal, not household-wide.
- Only Blush and Neon Syndicate are in scope; custom themes, user-uploaded images, and theme marketplaces are out of scope.
- Copy is English-only in this version; localization is out of scope.
- Neon Syndicate is inspired by a GTA-6-style street-luxe aesthetic but uses original artwork, typography, and wording; no game assets, logos, or trademarks are used.
- The device-local override wins whenever it exists; the synced profile theme is the fallback for a new device.
- Theme preference is non-financial metadata; it may sync through the member profile but must never affect money.
- Widget theming uses the member's active theme and may lag one refresh cycle.
- Account-linked loan payments are optional; unlinked payments remain planning-only.
- Cross-currency loan payments use the same locked-rate and rate-fallback principles already used for transactions and transfers.
- Account activity history may be introduced as part of this feature; it is the canonical place to see the linked debit.
- Deleting a loan with linked payments restores the linked account balances before removing history, because otherwise cash would disappear.
