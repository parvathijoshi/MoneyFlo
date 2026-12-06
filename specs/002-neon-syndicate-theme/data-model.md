# Data Model: Neon Syndicate Theme and Account-Linked Loan Payments

**Date**: 2026-12-06
**Feature**: [spec.md](./spec.md) | **Plan**: [plan.md](./plan.md)

## Theme Preference

Stored on the existing member profile document: `households/{householdId}/members/{uid}`.

| Field | Type | Notes |
|-------|------|-------|
| `themeID` | string? | `blush` or `neonSyndicate`; nil/unknown = Blush |

**Device override** (not stored in Firestore): `UserDefaults` key `moneyflo.theme.<uid>` containing one of the same values. Resolution order: device override → profile `themeID` → Blush.

**Rules**:
- Theme changes never modify financial documents.
- An unknown value falls back to Blush and is repaired on the next theme save.
- Offline changes persist locally and sync the profile value when connectivity returns.

## Theme

A named visual and verbal identity. Not persisted as a document; the identifier above is the only stored value.

| Theme | Surfaces | Accent | Supporting | Voice |
|-------|----------|--------|------------|-------|
| Blush | soft blush/pink gradients, white cards | rose `#D92F6E` | pastel yellow/orange/purple/mint | playful, cute, bestie |
| Neon Syndicate | matte black `#08080A` | gold `#D4AF37` | Miami neon `#FF2E88`, teal `#23D3C4` | street-luxe, PG-13, confident |

## Linked Loan Payment

Extends the existing `households/{householdId}/loans/{loanId}/payments/{paymentId}` document.

| Field | Type | Notes |
|-------|------|-------|
| `amountMinor` | integer | Base currency; > 0 and ≤ outstanding balance |
| `date` | timestamp | Not in the future |
| `accountId` | string? | Optional linked account |
| `accountAmountMinor` | integer? | Debit in account currency; required when `accountId` is present |
| `accountCurrency` | string enum? | `INR`, `CAD`, or `EUR` |
| `lockedRate` | decimal string? | Base → account currency; `"1"` when same currency |
| `rateSource` | enum? | `automatic` or `manual` |
| `rateTimestamp` | timestamp? | When the rate was locked |
| `adjustmentId` | string? | Linked `accountAdjustments/{id}` entry |
| `ownerId` | string | Loan owner |
| `createdAt` | timestamp | |

**Derived**:
- Loan balance = previous balance − `amountMinor`.
- Account balance delta = −`accountAmountMinor` (in `accountCurrency`).
- The payment never contributes to income, expenses, category spending, budgets, or summaries.

**State transitions**:
- Create: validate, lock rate, write payment + adjustment, reduce loan balance.
- Edit amount only: reuse `lockedRate`, recompute both amounts, reverse old adjustment, apply new.
- Edit account or date: lock a new rate, reverse old adjustment, apply new.
- Delete: reverse adjustment, restore loan balance, remove payment and adjustment.
- Delete loan: require confirmation, reverse all linked adjustments, remove payments.

## Account Activity Entry

Derived view over `households/{householdId}/accountAdjustments/{id}`.

| Field | Type | Notes |
|-------|------|-------|
| `accountId` | string | Linked account |
| `amountMinor` | integer | Signed amount in account currency; negative for loan payments |
| `date` | timestamp | Payment date |
| `note` | string? | "Loan payment: {loan name}" |
| `ownerId` | string | Payment owner |
| `createdAt` | timestamp | |

**Rules**: Activity entries affect the account balance but never income/expense totals, budgets, or summaries. Deleting the source loan payment removes the linked adjustment.

## Validation Rules

| Rule | Applies to |
|------|------------|
| Theme value is `blush`, `neonSyndicate`, or nil | Theme preference |
| Device override wins over profile value | Theme resolution |
| Payment amount > 0, ≤ loan balance, date not future | Linked loan payment |
| Account exists and belongs to the household | Linked loan payment |
| Cross-currency debit has a locked positive rate | Linked loan payment |
| One adjustment per linked payment; reversal restores exactly | Linked loan payment |
| Account deletion blocked while linked payments reference it | Account |
| Loan deletion with payments requires confirmation and reverses linked debits | Loan |

## State Transitions

- **Theme**: Blush ↔ Neon Syndicate, instant; persisted locally immediately, profile sync is eventual.
- **Loan payment**: created → edited (reverse/reapply) → deleted (reverse). A loan reaches `paidOff` at balance 0.
- **Device theme**: unset → explicit override; an explicit override persists across relaunches and profile syncs.
