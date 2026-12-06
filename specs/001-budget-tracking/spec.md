# Feature Specification: Personal Budget Tracking

**Feature Branch**: `001-budget-tracking`

**Created**: 2026-12-05

**Status**: Draft

**Input**: User description: "Build a personal budget tracking app for a single user to manage income, expenses, budgets, and savings goals. The user should be able to record transactions, categorize spending, set monthly budgets by category, track progress against budgets, and view spending summaries over time." Plus household scope added by the users: exactly two members (the user and her husband), shared data synced between their two iPhones, profile switching, per-person budgets, and no hosting cost beyond a free-tier cloud plan.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Share a two-member household and record transactions (Priority: P1)

As one of exactly two household members, I want my own profile and a shared, automatically synced ledger, so that my husband and I both see up-to-date accounts, entries, and each other's details whenever we switch profiles.

**Why this priority**: Shared identity, visibility, and sync are the foundation of the product. Without them the app would produce two separate ledgers and fail the household goal.

**Independent Test**: Create the household on one phone, join from a second phone with the invite, record transactions on each, and confirm both phones converge to the same data with correct attribution; verify a member cannot edit the other's entry and can switch profile views. This alone delivers a shared ledger.

**Acceptance Scenarios**:

1. **Given** a fresh install, **When** the first member signs in and creates a household with a base currency, **Then** the household is created and they can add accounts and transactions.
2. **Given** an existing household with one member, **When** the second member signs in and joins with the invite code, **Then** they join as the second member; **When** any third account attempts to join, **Then** it is rejected and no third member is added.
3. **Given** both members are online, **When** either records a transaction, **Then** it appears on both phones within 5 seconds, labeled with the creator's profile.
4. **Given** a member is offline, **When** they record entries, **Then** entries appear immediately on their phone and sync automatically when connectivity returns without data loss.
5. **Given** both members can view all household data, **When** either opens an entry created by the other, **Then** edit and delete actions are unavailable and are also rejected if attempted directly.
6. **Given** the profile switcher, **When** a member selects Me, Partner, or Household, **Then** the relevant data is shown without changing who is signed in.
7. **Given** an account, **When** the member records an income, expense, or transfer (including across currencies), **Then** balances and history update correctly for both members.
8. **Given** two accounts in different currencies, **When** the member records a transfer, **Then** the destination amount uses a converted rate that the member can review or override before saving.
9. **Given** invalid input (missing or zero/negative amount, missing date, category, or account, the same source and destination account, or a cross-currency transfer with no rate), **When** the member attempts to save, **Then** the entry is not saved and a clear error explains what to correct.
10. **Given** the app is open on the main screen, **When** the member starts a transaction, **Then** entry happens on a single screen where only essential details are needed, optional fields do not block saving, and the entry is saved immediately on that phone.
11. **Given** no suitable category exists, **When** the member creates a custom expense category named "Groceries", **Then** both household members can see and select it, and only its creator can rename or delete it.
12. **Given** a returning member, **When** recording a routine expense, **Then** it is completed in 15 seconds or fewer without leaving the main screen.

---

### User Story 2 - Set per-person budgets with a household total (Priority: P2)

As a household member, I want my own monthly category budgets, plus a combined household view, so that I can manage my personal spending while seeing how we are doing together.

**Why this priority**: Budgets turn shared recorded spending into actionable guidance, and per-person budgets respect each member's autonomy while the household view shows the combined picture.

**Independent Test**: Both members set budgets for the same category, record expenses attributed to each person, and verify personal progress and the combined household totals and over-budget states.

**Acceptance Scenarios**:

1. **Given** a base currency of CAD, **When** member A sets a 300 CAD budget for Groceries and member B sets a 200 CAD budget for Groceries for month M, **Then** each member sees their own budget, and the Household view shows a combined budget of 500 CAD.
2. **Given** member A records a 50 CAD expense and member B records a 40 CAD expense in Groceries in month M, **Then** A's personal budget shows 50 spent and 250 remaining, B's shows 40 spent and 160 remaining, and the Household view shows 90 spent and 410 remaining.
3. **Given** expenses recorded in accounts of different currencies, **When** budgets are viewed, **Then** each expense is converted to the base currency using the rate locked when it was saved.
4. **Given** a transfer between accounts, **When** any personal or household budget is viewed, **Then** the transfer is not counted as spending.
5. **Given** a member's spending exceeds their own budget, **When** they view it, **Then** it is clearly marked over budget with the overspend amount, and a budget-exceeded reminder is issued on the device where the crossing occurred.
6. **Given** budgets set for the previous month, **When** a member starts a new month, **Then** they can carry only their own budget amounts forward in one action.
7. **Given** exchange rates change after transactions are recorded, **When** historical budget progress is viewed, **Then** previously recorded spending does not change.
8. **Given** member A's budget, **When** member B attempts to edit it, **Then** editing is unavailable and the attempt is rejected by the shared-data rules.
9. **Given** a transaction is added, edited, deleted, or moved to another month, **When** the change syncs, **Then** the affected members' budget progress and the household totals recalculate immediately.

---

### User Story 3 - Review shared summaries with profile and currency switching (Priority: P3)

As a household member, I want monthly and multi-month summaries for Me, my partner, or the Household, in the base currency or any supported display currency, so that we can understand our finances across accounts and countries.

**Why this priority**: Historical insight drives better budgeting decisions and makes the shared data useful beyond the current month.

**Independent Test**: With transactions from both members across currencies, a member can open a monthly summary, switch between Me/Partner/Household scopes, filter by category and account, switch the display currency, and compare months.

**Acceptance Scenarios**:

1. **Given** transactions from both members, **When** the member opens the Household summary for month M, **Then** total income, total expenses, net, per-category expense breakdown, and per-account balances exactly match the underlying transactions converted to the base currency using locked rates, excluding transfers.
2. **Given** the Me or Partner scope, **When** selected, **Then** the summary reflects only entries created by that member.
3. **Given** a summary in the base currency, **When** the member switches the display currency to INR, CAD, or EUR, **Then** displayed equivalents use the latest available rate, are clearly labeled, and do not alter stored values or budgets.
4. **Given** a selected multi-month comparison, **Then** each month's income, expenses, and net are shown for the chosen scope and display currency.
5. **Given** category, transaction-type, or account filters, **When** applied, **Then** all totals reflect only the filtered transactions.
6. **Given** an account with transactions and transfers, **When** its activity is viewed, **Then** the activity reconciles exactly to its balance in the account's currency.
7. **Given** a month with no transactions, **Then** the summary shows zero values without errors.

---

### User Story 4 - Plan loan payoff as a household (Priority: P4)

As a household member, I want a loan screen that shows my loans, my husband's loans, and our combined debt, with payoff planning, so that we can see how much to pay each month and when we can be debt-free.

**Why this priority**: Debt payoff is a high-value shared financial goal, and knowing the required monthly amount or projected completion date turns debt reduction into an actionable plan.

**Independent Test**: Each member adds a loan, both see all loans and the combined total, and each can view plans for Me, Partner, or Household. The loan owner can log payments; the other member cannot edit them.

**Acceptance Scenarios**:

1. **Given** no loans, **When** a member adds a loan with a name, outstanding balance, and optional annual interest rate, **Then** it appears in the shared loan list labeled with its owner and total debt updates.
2. **Given** member A has loans of 1,000 and member B of 2,000 in the base currency, **When** the Household scope is selected, **Then** total debt shows 3,000; **When** Me is selected on A's phone, **Then** total debt shows 1,000.
3. **Given** a selected scope with total debt of 1,200 at 12% annual interest and a target closure date 12 months away, **When** the plan is calculated, **Then** the suggested monthly contribution is about 106.62.
4. **Given** a valid target closure date, **Then** the suggested monthly contribution is sufficient to close every loan in the selected scope by the target month when paid monthly.
5. **Given** a planned monthly contribution that covers interest, **When** the plan is calculated, **Then** a projected closure date is shown, with each month's payment applied to the highest-interest loan first.
6. **Given** a planned contribution that does not cover monthly interest across the selected scope, **Then** the app clearly states the debt will not be paid off at that rate and shows the minimum contribution needed to make progress.
7. **Given** the loan owner logs a payment linked to one of their accounts, **Then** the loan's outstanding balance decreases, the linked account balance decreases by the converted payment amount, total debt updates, and the plan recalculates; **Given** the other member attempts to log or edit a payment, **Then** it is rejected.
8. **Given** a loan with a 0% or missing interest rate, **Then** the planner treats it as interest-free and closes it by straight division across the target period.
9. **Given** loan data changes, **Then** the suggested contribution and projected closure date recalculate immediately for all affected scopes.

---

### User Story 5 - Track savings goals together (Priority: P5)

As a household member, I want my own savings goals and visibility of my partner's goals, so that we can each track progress while seeing the full household picture.

**Why this priority**: Savings goals extend the app from spending control to long-term planning, but they are not required for the core budgeting flow.

**Independent Test**: Each member creates a goal, both see both goals, only the owner can add or edit contributions, and Me/Partner/Household filters show the correct goals.

**Acceptance Scenarios**:

1. **Given** a member creates a goal with a target of 5,000 in the base currency and contributions totaling 1,250, **Then** the goal shows 25% progress and 3,750 remaining, visible to both members.
2. **Given** contributions meet or exceed the target, **Then** the goal is marked achieved, progress shows 100%, and remaining shows zero.
3. **Given** a goal's target date has passed and it is not achieved, **Then** it is marked overdue.
4. **Given** a contribution is edited or deleted by the goal owner, **Then** progress updates; **Given** the other member attempts the same, **Then** it is rejected.
5. **Given** an achieved goal, **When** its owner marks it complete, **Then** it is archived from the active goals list but remains viewable to both members.

---

### Edge Cases

- What happens when a third person tries to join the household? The join MUST be rejected once the household has two members, and the invite MUST be invalidated after the second member joins.
- What happens when either member is offline or the shared service is unreachable? The app must serve cached data, accept new entries locally, show a sync status, and sync queued changes automatically when connectivity returns without data loss.
- What happens when both members change the same entry at the same time? Only the entry's creator can edit it, so cross-member conflicts are prevented; conflicting edits from the same account are resolved last-write-wins per entry.
- What happens when a member tries to edit or delete another member's entry? The UI must hide the action and the shared backend rules must reject the attempt.
- What happens when the user switches profiles? The switch changes the view only; it never changes sign-in identity, edit permissions, or who an entry is attributed to.
- What happens when the base currency is changed after any account activity exists? The change must be prevented; the base currency is household-wide and fixed once activity exists.
- What happens when a personal budget's category spending includes the partner's expenses? It must not; personal budgets count only the owner's expense transactions, while the household view aggregates both members.
- What happens when a budget is created or lowered below spending that already happened? The over-budget state is shown immediately and one budget-exceeded reminder is issued for that episode on the device where the change is made.
- What happens when a budget-exceeded reminder is triggered on one phone? It is delivered in-app, and as an iOS local notification if permission is granted, on that device; the other phone shows the over-budget state after it syncs, but receives no cross-device push in this version.
- What happens when the user has denied notification permission? The in-app reminder is still shown, and saving is never blocked or delayed.
- What happens when several transactions push a category further over budget? At most one reminder is shown per personal budget per continuous over-budget episode; if spending returns within budget, a later overage may produce a new reminder.
- What happens if the invite code leaks or is reused? It is single-use, expires when the second member joins, and cannot admit a third account.
- What happens when a user tries to delete a category used by either member's transactions or budgets? Deletion must be prevented unless the affected items are reassigned first.
- What happens when a user tries to delete an account with transactions or transfers from either member? Deletion must be prevented until the affected entries are reassigned or deleted.
- What happens when a member tries to delete a loan with payment history? Explicit confirmation is required and the payment history is removed with the loan.
- What happens when a loan payment exceeds the outstanding balance or is dated in the future? It must be rejected with a clear error.
- What happens when a loan payment is linked to an account? It must debit that account in the account's currency, using a rate locked at save when currencies differ, appear in the account's activity as a loan payment, and never count as income, expense, budget usage, or summary spending.
- What happens when a loan with linked payments is deleted? The linked account debits must be reversed before the payment history is removed, and the deletion must require explicit confirmation.
- What happens when the target closure date is in the past or the current month? It must be rejected; at least one full month in the future is required.
- What happens when a loan is fully paid off? It must be marked paid off, excluded from the active total and plan for its owner and household scopes, and remain viewable.
- What happens with amounts in different currencies? They must never be summed or compared without conversion, and every displayed amount must be labeled with its currency.
- What happens when amounts include cents? All amounts and converted totals must be accurate to the cent with consistent rounding and no drift.
- What happens to transactions dated in a future month? They are allowed but counted only in the budget and summary for the month of their date.
- What happens at a month boundary? Entries belong to the calendar month of their date in the member's local time zone.
- What happens when duplicate-looking transactions are entered? They are separate records; no automatic deduplication.
- What happens when a member signs in on a replacement phone? Their household data is restored from the shared store, and offline cached data on the old device must not conflict with current share rules.
- What happens when the free-plan usage limits are reached? The app must surface a clear service limit message, avoid data loss by keeping local queued changes, and never enable billing automatically.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: System MUST support exactly one household with exactly two members; no third member can join, and member removal or replacement is out of scope for this version.
- **FR-002**: Each member MUST have their own authenticated account and profile with a display name; members MUST be able to edit their own profile, and both members MUST be able to view each other's profiles.
- **FR-003**: The first member MUST be able to create the household and choose its base currency. The second member MUST join through a single-use invite code that becomes invalid once the second member joins.
- **FR-004**: Both members MUST be able to view all household financial data, including each other's accounts, transactions, transfers, budgets, summaries, goals, loans, and loan payments.
- **FR-005**: Every user-created item MUST record its creator. Only the creator MAY edit or delete that item; the restriction MUST be enforced by the shared backend's security rules and reflected in the UI.
- **FR-006**: The profile switcher (Me, Partner, Household) MUST act as a view filter only. It MUST NOT change the authenticated member, edit permissions, or the attribution of new entries.
- **FR-007**: Changes made on either phone MUST sync to the other automatically when both are online, with creator attribution preserved, and appear within 5 seconds.
- **FR-008**: The app MUST work offline using local cached data, accept new entries locally, show sync status, and automatically sync queued changes when connectivity returns without data loss; conflicting edits from the same account MUST resolve last-write-wins per item.
- **FR-009**: The base currency MUST be chosen when the household is created, shared by both members, and MUST NOT change once any account activity exists.
- **FR-010**: All financial data MUST be stored in a free-tier cloud sync service for the household. The app MUST NOT enable billing or require a paid hosting service, and its sync design MUST stay within the chosen plan's free usage limits without data loss.
- **FR-011**: Only the two authenticated household members MAY access the household's data. No analytics, advertising, or other third-party sharing of financial data is permitted; only currency identifiers may be sent to the exchange-rate service.
- **FR-012**: Members MUST be able to create, rename, and delete accounts, each with a name, a type supporting at least checking, savings, cash, and credit card, and a currency chosen from at least INR, CAD, and EUR. Accounts are owned by their creator: both members can view them, but only the creator can rename or delete them.
- **FR-013**: Account names MUST be unique across the household, ignoring case and surrounding whitespace.
- **FR-014**: An account's currency MUST be fixed once the account has any transactions or transfers; it may be changed only while empty.
- **FR-015**: Each account MUST have an editable opening balance (editable by its owner). System MUST display a current balance in the account's currency derived from the opening balance, the exact sum of all transactions and transfers affecting it, and any non-income, non-spending adjustments such as reconciliation entries and linked loan payments.
- **FR-016**: Members MUST be able to record transfers between two distinct accounts, with an amount, date, source account, destination account, and optional note. Transfers are owned by their creator; both members can view them, but only the creator can edit or delete them.
- **FR-017**: For same-currency transfers, the destination amount MUST equal the source amount. For cross-currency transfers, System MUST compute the destination amount using the applicable exchange rate, let the member review or override it before saving, and record it.
- **FR-018**: Transfers MUST affect both account balances but MUST NOT count as income, expense, category spending, or budget usage.
- **FR-019**: Members MUST be able to record income and expense transactions with an amount, date, category, description, account, and optional note, denominated in the account's currency. A transaction is attributed to the member who creates it.
- **FR-020**: Each transaction MUST belong to exactly one existing account, and each category MUST be typed as income or expense. The category type MUST match the transaction type.
- **FR-021**: Members MUST be able to edit and delete their own transactions only.
- **FR-022**: System MUST provide shared default categories that both members can use and that cannot be renamed or deleted. Members MAY create custom categories, which are visible to both members; only the creator MAY rename or delete a custom category, and only when no transaction or budget from either member uses it.
- **FR-023**: Category names MUST be unique across the household, ignoring case and surrounding whitespace.
- **FR-024**: System MUST validate that an entry's amount is greater than zero, its date is present and valid, its account exists, its category exists and matches the transaction type, transfer accounts are distinct, and a cross-currency transfer has an applicable rate. Invalid entries MUST NOT be saved and MUST show a clear error.
- **FR-025**: System MUST represent monetary amounts accurately to the cent. Totals, balances, and converted amounts MUST equal the exact sum of their constituent entries with consistent rounding and no drift.
- **FR-026**: Members MUST be able to browse, sort (at least by date), and filter (at least by date range, category, income/expense type, account, and member) the shared transaction history.
- **FR-027**: Transaction entry MUST be available directly from the main screen and require only essential details (amount, date, category, description, and account); optional fields MUST NOT block saving. New entries MUST be attributed to the signed-in member.
- **FR-028**: Saving a transaction MUST record it immediately on the local device, update locally visible balances and budget figures, and show it in the transaction history without a separate sync or confirmation step; syncing to the partner follows FR-007 and FR-008.
- **FR-029**: A returning member MUST be able to record a routine expense in 15 seconds or fewer without leaving the main screen.
- **FR-030**: System MUST obtain exchange rates for supported currency pairs automatically from a public rate service and MUST allow each member to manually override any rate for their own new entries; the source and timestamp of the rate in use MUST be visible.
- **FR-031**: Automatic rate requests MUST send only currency identifiers and MUST NOT transmit any financial data or transaction details.
- **FR-032**: System MUST lock the exchange rate applied to each transaction and transfer when it is first saved. Later rate changes MUST NOT alter recorded amounts, historical budgets, or summaries.
- **FR-033**: If a member changes a transaction's account, date, or explicitly refreshes its rate, System MUST apply and lock a new rate; amount-only or category-only edits MUST retain the original locked rate.
- **FR-034**: Members MUST be able to view any monetary amount or summary converted into any supported currency. Such display conversion MUST use the latest available rate, be clearly labeled, and MUST NOT alter stored values, budget amounts, or budget progress.
- **FR-035**: Recording MUST NOT be blocked by a rate-service outage: the app must fall back to a labeled last-known rate, or let the member enter a manual rate, within the same entry flow.
- **FR-036**: Amounts in different currencies MUST never be summed or compared without conversion, and every displayed amount MUST be labeled with its currency.
- **FR-037**: Members MUST be able to set monthly budgets for their own expense categories. At most one budget MAY exist per member per category per month; no separate household budget is stored, and the Household view is derived by summing both members' budgets and spending.
- **FR-038**: A personal budget's spending MUST include only expense transactions created by the budget's owner; income and transfers MUST NOT contribute. The Household view MUST aggregate both members' budgets, spending, and overspend per category.
- **FR-039**: For each personal budget, System MUST show the budget amount, amount spent, amount remaining, and percentage used in the base currency, with each transaction converted using its locked rate.
- **FR-040**: System MUST clearly flag an over-budget personal budget and show its overspend amount; the Household view MUST show combined over-budget state and overspend.
- **FR-041**: Members MUST be able to carry their own previous-month budget amounts forward to a new month in a single action.
- **FR-042**: Budget progress MUST recalculate immediately whenever a relevant transaction or budget changes, locally and after sync.
- **FR-043**: System MUST notify the member whose budget is exceeded when a saved transaction or a budget change crosses the limit: in the app always, and as an iOS local notification when permission is granted. The reminder MUST name the category, budget, spent, and overspend amounts in the base currency, MUST be limited to one per budget per continuous over-budget episode, and MUST NOT delay or block the save. The other member's device shows the over-budget state after sync but receives no cross-device push.
- **FR-044**: Members MUST be able to enable or disable their own budget-exceeded reminders. When disabled, no reminders are shown for that member, but the over-budget indicator remains.
- **FR-045**: Device notifications MUST NOT expose transaction descriptions, account names, or other financial details; only category and base-currency budget figures may be shown.
- **FR-046**: System MUST provide a monthly summary in the base currency for a selected scope (Me, Partner, or Household) showing total income, total expenses, net result, per-category expense breakdown, and per-account balances.
- **FR-047**: Members MUST be able to view totals side by side across a user-selected range of months for the selected scope and display currency.
- **FR-048**: Summaries MUST support filtering by category, transaction type, account, and member scope, with all totals reflecting the active filters.
- **FR-049**: Members MUST be able to create savings goals with a name, target amount, and optional target date in the base currency. Goals are owned by their creator: both members can view them, but only the owner can edit or delete them.
- **FR-050**: Goal owners MUST be able to record, edit, and delete contributions (amount and date in the base currency); the other member can view but not modify them.
- **FR-051**: For each savings goal, System MUST show progress percentage, amount contributed, amount remaining, and status (active, achieved, overdue, or completed).
- **FR-052**: A savings goal MUST be marked achieved when contributions meet or exceed its target; remaining MUST never be negative and progress MUST show 100% once achieved. A goal with a past target date below target MUST be marked overdue.
- **FR-053**: Savings contributions MUST be tracked separately from expenses and MUST NOT reduce category budget availability or alter account balances; recording a contribution is a tracking-layer action only.
- **FR-054**: System MUST provide a shared loan screen showing all loans labeled by owner, with total debt for the selected scope (Me, Partner, or Household). Loans are owned by their creator: both members can view them, but only the owner can edit or delete them.
- **FR-055**: Loan owners MUST be able to create and edit loans with a name and outstanding balance in the base currency; each loan MAY have an optional annual interest rate, treated as 0% when absent.
- **FR-056**: Members MUST be able to set a target closure date for the selected scope. System MUST calculate the total monthly contribution required to close all loans in that scope by the target date, accounting for monthly interest.
- **FR-057**: Members MUST be able to enter a planned monthly contribution for the selected scope. System MUST project the overall payoff date, accounting for monthly interest, applying each month's payment to the highest-interest loan first, and MUST warn with the minimum required contribution when the plan would never pay off the debt.
- **FR-058**: The loan screen MUST show total debt, each loan's balance, interest rate, owner, and status, the target closure date, the suggested monthly contribution, the planned monthly contribution, and the projected closure date for the selected scope.
- **FR-059**: Loan owners MUST be able to log payments against their loans, each with an amount, a date, and an optional linked account. A payment MUST reduce the loan's outstanding balance, update totals, and recalculate plans immediately. When an account is linked, the payment MUST also debit that account in the account's currency, using a rate locked at save when the account currency differs from the base currency. Payment amounts MUST be greater than zero, MUST NOT exceed the outstanding balance, MUST NOT be dated in the future, and MUST reference an existing account when linked.
- **FR-060**: A loan with zero outstanding balance MUST be marked paid off, excluded from active totals and plans, and remain viewable in a paid-off state.
- **FR-061**: Suggested contributions and projected closure dates MUST be accurate to the cent and the month; a suggested contribution MUST be sufficient to close every loan in scope by the target month when paid monthly.
- **FR-062**: Unlinked loans, loan payments, and payoff plans MUST NOT affect account balances, transactions, categories, budgets, or spending summaries. A linked loan payment MUST affect only its linked account's balance and activity; it MUST NOT count as income, expense, category spending, budget usage, or summary spending.
- **FR-063**: Deleting a loan with payment history MUST require explicit confirmation, MUST reverse any linked account debits, and MUST remove its payment history with it.
- **FR-064**: System MUST prevent deletion of a category used by either member's transactions or budgets, and of an account used by either member's transactions or transfers, until the affected entries are reassigned or deleted.
- **FR-065**: All user data MUST persist between sessions locally and sync across the household as described in FR-007 and FR-008.
- **FR-066**: The app MUST be a native iOS app optimized for iPhone use and installable on iOS devices; Android and desktop support are out of scope.
- **FR-067**: Financial data MUST remain private to the two household members. It may be stored only in the household's free-tier cloud sync project, accessed only by those two authenticated accounts; no other party may receive financial data beyond the currency identifiers described in FR-031.

### Key Entities *(include if feature involves data)*

- **Household**: The single shared workspace. Attributes: household ID, member references (exactly two), base currency, creator reference, invite state, creation time.
- **Member Profile**: One of the two authenticated members. Attributes: authenticated user reference, display name, avatar/preferences, reminder setting, manual rate overrides. Each member can edit their own profile and view the other's.
- **Account**: A financial container such as checking, savings, cash, or credit card. Attributes: name (household-unique, case-insensitive), type, currency (INR/CAD/EUR), opening balance, owner reference, derived current balance. Both members view; only the owner edits.
- **Transaction**: A single income or expense entry. Attributes: type, amount in the account's currency, date, account reference, category reference, description, optional note, creator/owner reference, locked exchange rate to base currency, derived base-currency amount. Only its creator edits.
- **Transfer**: A movement of money between two distinct accounts. Attributes: source amount and currency, destination amount and currency, locked rate, date, source account, destination account, optional note, creator reference. Never treated as income or expense.
- **Category**: A spending or income grouping. Attributes: name (household-unique), type, default/custom flag, creator reference for custom categories, active status. Default categories are shared and read-only; custom categories are editable only by their creator.
- **Monthly Budget**: A personal spending limit for one expense category in one calendar month. Attributes: owner reference, category reference, month, limit amount in the base currency, derived household aggregate in the Household view. Only the owner edits.
- **Exchange Rate**: A conversion rate for a currency pair. Attributes: pair, rate, source (automatic or manual override), timestamp. Cached on each device; manual overrides are per member; locked rates are stored with synced entries.
- **Reminder Episode**: Local tracking of a personal budget's over-budget state for duplicate suppression. Attributes: budget reference, episode active flag, reminder sent flag, device-local.
- **Savings Goal**: A financial target owned by a member. Attributes: name, target amount in base currency, optional target date, owner reference, derived progress, status.
- **Goal Contribution**: A payment toward a savings goal. Attributes: goal reference, owner reference, amount, date, optional note. Does not alter account balances.
- **Loan**: A debt owned by a member. Attributes: name, outstanding balance in base currency, optional annual interest rate, owner reference, status (active or paid off), payment history.
- **Loan Payment**: A payment logged by a loan's owner. Attributes: loan reference, base-currency amount, date, optional linked account, account-currency debit amount, and locked conversion rate. Reduces the outstanding balance and, when linked, the account balance; never an income, expense, category, or budget entry.
- **Debt Payoff Plan**: Derived plan per selected scope (Me, Partner, Household). Attributes: target closure date, planned monthly contribution, required monthly contribution, projected closure date, allocation rule (highest-interest loan first).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Two people can create a household and join from a second phone within 5 minutes.
- **SC-002**: A change made on one phone while both are online appears on the other phone within 5 seconds, with creator attribution intact.
- **SC-003**: Offline entries sync automatically when connectivity returns, with 100% preservation in automated checks.
- **SC-004**: Switching between Me, Partner, and Household views takes one action and updates within 1 second.
- **SC-005**: 100% of attempts by one member to edit or delete the other member's items are rejected in automated security checks.
- **SC-006**: 100% of third-member join attempts are rejected, and the invite is invalid after the second member joins.
- **SC-007**: Household budget totals always equal the sum of both members' personal budgets and spending to the cent.
- **SC-008**: A first-time user can create an account and record their first transaction in under 2 minutes from first launch.
- **SC-009**: Adding, editing, or deleting an entry updates locally visible balances, budgets, and summary figures within 1 second.
- **SC-010**: A member can set budgets for all of their expense categories and see progress for the current month within 3 minutes.
- **SC-011**: Monthly summaries and multi-month comparisons covering up to 5 years of data (about 10,000 transactions) are displayed within 2 seconds.
- **SC-012**: 100% of displayed totals reconcile exactly with the underlying transactions to the cent, including conversions using locked rates; automated checks find no rounding drift.
- **SC-013**: A member can find the amount they spent in any category for the current month within 10 seconds of opening the app.
- **SC-014**: At least 90% of first-time users complete the core flow (create/join household, record an income and an expense, set one budget, view a summary) without assistance.
- **SC-015**: Account balances always equal the opening balance plus the exact sum of that account's transactions and transfers in its own currency; transfers never alter income or expense totals.
- **SC-016**: A returning member can record a routine expense in 15 seconds or fewer without leaving the main screen.
- **SC-017**: A member can switch any summary between INR, CAD, and EUR with one action, and displayed equivalents update immediately.
- **SC-018**: 100% of cross-currency transfers reconcile both affected balances exactly using the stored rate and recorded destination amount.
- **SC-019**: Recording is never blocked by an exchange-rate service outage: a member can enter a manual rate and complete the entry in the same flow.
- **SC-020**: A member can add multiple loans and see personal and household total debt within 2 minutes.
- **SC-021**: Given any valid target closure date, the suggested monthly contribution is displayed within 1 second, and amortization checks confirm it closes every loan in scope by the target month.
- **SC-022**: Given any planned monthly contribution, the projected closure date is displayed within 1 second; when the contribution cannot cover interest, a clear warning and the minimum required contribution are shown.
- **SC-023**: 100% of loan payments reconcile the outstanding balance exactly, and loan data never alters account, budget, or summary totals.
- **SC-024**: A budget-exceeded reminder appears within 1 second of the save or budget change that crosses the limit, with no more than one reminder per budget per continuous episode.
- **SC-025**: 100% of entries that trigger a reminder save successfully, even when notifications are denied or reminder delivery fails.
- **SC-026**: Normal two-person usage stays within the chosen free-tier cloud plan's quotas for a full monthly cycle in automated usage modeling, with no billing enabled.

## Assumptions

- The household has exactly two members (the user and her husband). No third member, member removal, or member replacement is supported in this version; a replacement phone signs in to the same member account.
- The app uses a free-tier cloud sync service with authentication. No payment method or billing is enabled, and normal usage stays within the free quotas. Financial data is stored in the household's cloud project and is accessible only to the two authenticated members through access rules.
- Each member signs in with their own account credentials on their own phone. Profile switching is a view filter and does not allow impersonation or editing another member's items.
- The app is offline-first: the local cache serves reads, writes queue while offline, and last-write-wins applies per item if the same account edits the same item from multiple devices. Because only the creator can edit an item, cross-member conflicts are not expected.
- The base currency is household-wide and is fixed after the first account activity because locked historical rates are defined against it.
- Per-person budgets are the source of truth; the household budget view is derived by summing both members' personal budgets, spending, and overspend. There is no separate household budget to edit.
- Budget-exceeded reminders are local to the device where the crossing occurs. Cross-device push notifications are out of scope because they would require push entitlements and a paid Apple Developer Program membership.
- Default categories are shared and read-only. Custom categories are visible household-wide and editable only by their creator while unused.
- Accounts can be used by either member for their own transactions; account metadata is editable only by the account's creator. Transactions, transfers, budgets, goals, loans, and payments are editable only by their creators.
- The primary platform is a native iOS app for iPhone; Android and desktop support are not required. Personal-device builds use a free Apple developer account, which is sufficient for local notifications and has no hosting cost; free provisioning profiles require periodic reinstall.
- Supported currencies are INR, CAD, and EUR. Additional currencies, cryptocurrency, and precious metals are out of scope.
- Exchange rates are fetched per device from Frankfurter (ECB reference rates) using currency identifiers only, with manual overrides per member. Locked rates are synced with entries.
- Transactions are entered manually. Bank connections, automatic imports, receipt scanning, and recurring-transaction automation are out of scope.
- Budgets exist only for expense categories and only on a monthly cadence. Transfer fees, if any, are recorded as separate expenses.
- Savings goals and contributions are stated in the base currency and are a tracking layer independent of accounts and budgets.
- Loan planning supports multiple loans with optional fixed annual interest rates compounded monthly. Loan balances are user-maintained; the app models interest in forecasts only. Projections apply payments to the highest-interest loan first; snowball or custom allocation strategies are out of scope.
- A loan payment may optionally be linked to an account. When linked, the account balance and activity reflect the payment (with a locked rate for cross-currency accounts); when unlinked, the payment remains planning-only.
- Investment tracking, debt amortization schedules, tax calculations, bill reminders, financial advice, data export, and backup are out of scope.
- The user's local time zone defines calendar months for all reporting.
- No analytics, advertising, or other third-party sharing of financial data is permitted beyond the cloud storage needed for the household and the currency identifiers used for rates.
