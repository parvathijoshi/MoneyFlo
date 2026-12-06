# Data Model: Personal Budget Tracking (MoneyFlo)

**Date**: 2026-12-05
**Feature**: [spec.md](./spec.md) | **Plan**: [plan.md](./plan.md)

## Conventions

- **Scope**: Every shared document lives under `households/{householdId}/...`. Only the two members listed in the household's `memberUids` may read it.
- **Ownership**: Every user-created document stores `ownerId` (the Firebase Auth UID of its creator). Both members can read all documents; only the owner may update or delete. This is enforced by Firestore security rules and mirrored in the UI.
- **Money**: Stored as integer minor units (cents) in `Int64`-range number fields (`*Minor`). Rates are stored as decimal strings and parsed into `Decimal`. All three supported currencies use two decimal places.
- **Dates**: Firestore `Timestamp`; calendar-month calculations use the device's local time zone.
- **Audit fields**: `createdAt`, `updatedAt` (server timestamps where possible).
- **Months**: Encoded as `YYYY-MM` strings for budget document IDs and queries.

## Household and Members

### households/{householdId}

| Field | Type | Notes |
|-------|------|-------|
| `memberUids` | array<string> | Exactly two authenticated member UIDs |
| `baseCurrency` | string enum | `INR`, `CAD`, `EUR`; set at creation |
| `createdBy` | string | UID of the first member |
| `createdAt` | timestamp | |
| `invite` | map | `{ email, code, active, createdBy, createdAt }`; single use |
| `activityStartedAt` | timestamp? | Set on first account activity; base currency becomes immutable |

**Rules**: The second member joins only via the email-bound, single-use invite; after two members exist, further joins fail. Base currency cannot change after `activityStartedAt` is set. Member profiles are subdocuments; profile edits are owner-only.

### households/{householdId}/members/{uid}

| Field | Type | Notes |
|-------|------|-------|
| `displayName` | string | Editable by this member; visible to both |
| `avatarColor` | string? | Optional profile color/emoji |
| `remindersEnabled` | boolean | Per-member reminder preference |
| `manualRateOverrides` | map | Pair key (e.g., `CAD_INR`) → `{ rate: string, updatedAt }` |
| `createdAt` | timestamp | |

## Accounts

### households/{householdId}/accounts/{accountId}

| Field | Type | Notes |
|-------|------|-------|
| `name` | string | Household-unique, case-insensitive (validated in app) |
| `type` | string enum | `checking`, `savings`, `cash`, `creditCard` |
| `currency` | string enum | `INR`, `CAD`, `EUR` |
| `openingBalanceMinor` | integer | In the account's currency |
| `adjustmentMinor` | integer? | Reconciliation delta; affects balance but never income/spending. Nil for older accounts |
| `ownerId` | string | Creator; only owner renames/deletes |
| `createdAt`, `updatedAt` | timestamp | |

**Derived**: `currentBalanceMinor = openingBalanceMinor + adjustmentMinor + income + transfersIn − expenses − transfersOut − linkedLoanPayments` in the account's own currency.
**Rules**: Currency immutable once any transaction or transfer references the account. Deletion blocked while referenced by either member's transactions, transfers, bills, or linked loan payments. Name uniqueness validated across the household.

## Categories

### households/{householdId}/categories/{categoryId}

| Field | Type | Notes |
|-------|------|-------|
| `name` | string | Household-unique, case-insensitive |
| `type` | string enum | `income`, `expense` |
| `isDefault` | boolean | Default categories are shared and read-only |
| `ownerId` | string? | Present for custom categories only |
| `active` | boolean | |

**Rules**: Default categories cannot be renamed or deleted. Custom categories are visible to both; only the owner may rename/delete, and only when no transaction or budget from either member references them. Document IDs use a normalized name+type slug to help enforce uniqueness.

## Transactions

### households/{householdId}/transactions/{transactionId}

| Field | Type | Notes |
|-------|------|-------|
| `type` | string enum | `income`, `expense` |
| `amountMinor` | integer | Positive; in the account's currency |
| `date` | timestamp | Transaction date; may be future-dated |
| `accountId` | string | Existing account |
| `categoryId` | string | Existing category; type must match |
| `description` | string | Required |
| `note` | string? | Optional |
| `ownerId` | string | Creator; only owner edits/deletes |
| `baseCurrency` | string | Household base currency at save time |
| `lockedRate` | string | Decimal string, account currency → base currency |
| `baseAmountMinor` | integer | Derived at save with half-up rounding |
| `rateSource` | string enum | `automatic`, `manual` |
| `rateTimestamp` | timestamp | When the rate was obtained |
| `createdAt`, `updatedAt` | timestamp | |

**Rules**: `amountMinor > 0`; account and category must exist; category type = transaction type; the base amount is computed once and stored. Amount-only/category-only edits retain the locked rate; changing account/date/rate re-locks. Only `ownerId` may edit/delete.

## Transfers

### households/{householdId}/transfers/{transferId}

| Field | Type | Notes |
|-------|------|-------|
| `sourceAccountId`, `destinationAccountId` | string | Must be distinct and exist |
| `sourceAmountMinor` | integer | In source currency |
| `sourceCurrency` | string | Derived from the source account |
| `destinationAmountMinor` | integer | In destination currency |
| `destinationCurrency` | string | Derived from the destination account |
| `lockedRate` | string | Source → destination |
| `rateSource` | string enum | `automatic`, `manual` |
| `rateTimestamp` | timestamp | |
| `date` | timestamp | |
| `note` | string? | |
| `ownerId` | string | Creator; only owner edits/deletes |
| `createdAt`, `updatedAt` | timestamp | |

**Rules**: Cross-currency transfers compute the destination amount at the applicable rate; the member can override before saving. Same-currency transfers use a 1:1 rate. Transfers affect balances only and never contribute to income, expense, spending, or budgets.

## Monthly Budgets

### households/{householdId}/budgets/{budgetId}

Document ID convention: `{ownerId}_{categoryId}_{YYYY-MM}` (guarantees at most one budget per member/category/month).

| Field | Type | Notes |
|-------|------|-------|
| `ownerId` | string | The member whose personal budget this is |
| `categoryId` | string | Expense category |
| `month` | string | `YYYY-MM` |
| `limitMinor` | integer | Base-currency limit |
| `createdAt`, `updatedAt` | timestamp | |

**Derived, not stored**:
- Personal `spentMinor` = sum of `baseAmountMinor` for expense transactions with `ownerId = budget.ownerId`, `categoryId = budget.categoryId`, in `month`, across all accounts, transactions excluded.
- Personal remaining = `limitMinor − spentMinor`; percentage = spent / limit.
- Household view per category/month = sum of both members' budgets and spending; household remaining and overspend = aggregates.
- Over-budget when `spentMinor > limitMinor`.

**Reminder episodes** (device-local, not synced): per budget document ID, `{ episodeActive: Bool, reminderSent: Bool, lastCrossedAt: timestamp }`. Episode starts on within→over transition, ends on over→within; one reminder per episode.

## Exchange Rates

### Local cache (per device)

| Field | Type | Notes |
|-------|------|-------|
| `pair` | string | e.g., `CAD_INR` |
| `rate` | decimal string | |
| `source` | enum | `automatic`, `manual` |
| `timestamp` | date | |
| `effectiveDate` | string? | Provider date |
| `stale` | boolean | True when using a last-known rate |

Manual overrides live in the member profile (`manualRateOverrides`) and apply to new entries created by that member until changed. Locked rates are stored with each synced transaction/transfer.

## Savings Goals

### households/{householdId}/savingsGoals/{goalId}

| Field | Type | Notes |
|-------|------|-------|
| `name` | string | |
| `targetMinor` | integer | Base currency |
| `targetDate` | timestamp? | |
| `ownerId` | string | Creator; only owner edits/deletes |
| `status` | enum | `active`, `achieved`, `overdue`, `completed` (derived + explicit completion) |
| `createdAt`, `updatedAt` | timestamp | |

### households/{householdId}/savingsGoals/{goalId}/contributions/{contributionId}

| Field | Type | Notes |
|-------|------|-------|
| `amountMinor` | integer | Base currency |
| `date` | timestamp | |
| `note` | string? | |
| `ownerId` | string | Must equal the goal owner; only owner adds/edits/deletes |
| `createdAt` | timestamp | |

**Derived progress**: contributed = sum of contributions; percentage = contributed / target (100% once achieved); remaining = max(target − contributed, 0). Status: achieved when contributed ≥ target; overdue when target date is past and not achieved; completed when the owner archives an achieved goal. Contributions never affect accounts or budgets.

## Loans and Payments

### households/{householdId}/loans/{loanId}

| Field | Type | Notes |
|-------|------|-------|
| `name` | string | |
| `balanceMinor` | integer | Base currency; current outstanding balance |
| `annualRate` | decimal string? | Annual nominal rate; absent = 0% |
| `ownerId` | string | Creator; only owner edits/deletes and logs payments |
| `status` | enum | `active`, `paidOff` |
| `createdAt`, `updatedAt` | timestamp | |

### households/{householdId}/loans/{loanId}/payments/{paymentId}

| Field | Type | Notes |
|-------|------|-------|
| `amountMinor` | integer | Base currency; > 0 and ≤ current loan balance |
| `date` | timestamp | Not in the future |
| `accountId` | string? | Optional linked account; must exist when present |
| `accountAmountMinor` | integer? | Debit in the account's currency; equals `amountMinor` when currencies match |
| `accountCurrency` | string enum? | Currency of the linked account |
| `lockedRate` | decimal string? | Base → account currency rate locked at save |
| `rateSource`, `rateTimestamp` | enum?, timestamp? | Source and time of the locked rate |
| `adjustmentId` | string? | Linked account adjustment; used to reverse/reapply the debit |
| `ownerId` | string | Must equal the loan owner |
| `createdAt` | timestamp | |

**Rules and transitions**:
- Logging a payment reduces `balanceMinor` by the payment amount in one client transaction; editing/deleting restores it.
- When a payment is linked to an account, the account balance is reduced by `accountAmountMinor`, and a corresponding account activity entry records the loan payment. Cross-currency payments lock the conversion rate at save.
- Editing a linked payment reverses the previous account effect and applies the new one; changing the account or date locks a new rate, while amount-only edits reuse the locked rate. Deleting restores both balances exactly.
- Deleting a loan with linked payments requires explicit confirmation and reverses all linked account debits before removing payment history.
- When `balanceMinor` reaches 0, status becomes `paidOff`; it is excluded from active totals and plans but remains viewable. Editing the balance above 0 restores `active`.
- Loan payments never count as transactions, income, expenses, category spending, budget usage, or summary spending, even when they affect an account balance.

### Derived Debt Payoff Plan (not persisted)

Scope: Me, Partner, or Household. Inputs: target closure date, planned monthly contribution (per selected scope, stored in local view state or member preferences). Outputs:
- Required monthly contribution to close all in-scope loans by the target month (sum of per-loan amortized payments, each rounded up to the cent).
- Projected closure date from the planned contribution (monthly simulation, interest accrual, highest-interest-first allocation).
- Warning and minimum contribution when the payment cannot cover monthly interest.

## Relationships

```text
Household 1─2 Members
Household 1─* Accounts
Household 1─* Categories
Household 1─* Transactions  *─1 Account, *─1 Category, *─1 Member(owner)
Household 1─* Transfers     *─2 Accounts, *─1 Member(owner)
Household 1─* Budgets       *─1 Member(owner), *─1 Category
Household 1─* SavingsGoals  *─1 Member(owner) 1─* Contributions
Household 1─* Loans         *─1 Member(owner) 1─* Payments
```

## Ownership Matrix

| Entity | View | Create | Edit/Delete |
|--------|------|--------|-------------|
| Household | Both members | First member | Join only via invite; settings owner rules |
| Member profile | Both members | Self | Self only |
| Account | Both | Any member | Creator only |
| Category (custom) | Both | Any member | Creator only, if unused |
| Category (default) | Both | Seeded at household creation | Nobody |
| Transaction | Both | Any member (owner = creator) | Creator only |
| Transfer | Both | Any member | Creator only |
| Budget | Both | Any member (own budget) | Owner only |
| Savings goal | Both | Any member | Creator only |
| Contribution | Both | Goal owner | Goal owner only |
| Loan | Both | Any member | Creator only |
| Loan payment | Both | Loan owner | Loan owner only |

## Validation Rules (from spec)

| Rule | Applies to |
|------|------------|
| Amount > 0; date valid; account exists | Transaction, transfer, loan payment |
| Category exists and matches transaction type | Transaction |
| Transfer accounts distinct; cross-currency rate present | Transfer |
| Monetary accuracy to the cent; consistent half-up rounding | All amounts and conversions |
| Account/category names unique per household (case-insensitive) | Account, category |
| Account currency immutable after activity | Account |
| Base currency immutable after activity | Household |
| Payment ≤ outstanding balance; date not future; account exists when linked; rate present for cross-currency accounts | Loan payment |
| Target closure date ≥ one full month ahead | Debt plan |
| Only creator edits/deletes | All user-created entities (security rules) |
| Deletion blocked while referenced | Account, category, and accounts used by linked loan payments; loan deletion requires confirmation and reverses linked debits |
| Household has exactly two members | Household |

## State Transitions

- **Household**: created (1 member) → joined (2 members); invite active → used/invalid. No member removal in v1.
- **Savings goal**: active → achieved (contributions ≥ target) → completed (owner archives); active/achieved → overdue (past target date, below target). Reverts as data changes.
- **Loan**: active → paidOff (balance 0); paidOff → active if an edit restores a positive balance.
- **Budget episode**: withinBudget → overBudget (issue one reminder) → withinBudget (reset episode).
- **Sync status**: synced ↔ pendingWrites; offline with queued writes → synced on reconnect; service-limit warning when free-tier limits are reached.

## Indexes and Query Notes

- Composite indexes: transactions by `date` (asc/desc) possibly with `ownerId` or `accountId`; budgets by `month`; loans by `ownerId`; goals by `ownerId`.
- Current-month listeners use `date` range + owner/account filters; historical queries paginate by date.
- Avoid collection-wide listeners; see plan/research for free-tier strategy.

## Security Rules

The access model is defined in [contracts/firestore-security-rules.md](./contracts/firestore-security-rules.md). Rules enforce household membership for reads and `ownerId` equality for create/update/delete, plus the two-member join restriction.
