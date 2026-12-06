# Contract: Firestore Security Rules

**Feature**: Personal Budget Tracking (MoneyFlo)
**Date**: 2026-12-05
**Type**: Server-side access contract for the shared household data

The exact `firestore.rules` syntax will be finalized during implementation and tested against the Firebase Emulator Suite. This document defines the required behavior and invariants that the rules must enforce. Rules are the authority; UI restrictions are only a convenience.

## Authentication

- Firebase Authentication (email/password) is required for every read and write.
- Each member has a stable Firebase UID.
- A household document lists exactly two member UIDs: `memberUids`.

## Read access

- `households/{householdId}` and every document in its subcollections may be read only when `request.auth.uid in household.memberUids`.
- This applies to members, accounts, categories, transactions, transfers, budgets, savings goals, contributions, loans, and payments.
- Unauthenticated users and non-members must receive permission denied for all household data.

## Create access (edit-own)

- A member may create a document only when:
  - They are a member of the household.
  - `request.resource.data.ownerId == request.auth.uid`.
  - Required validation fields are present and well-typed (amounts, dates, enums, references).
- Creation of default categories during household setup is allowed only for the household creator and only with `isDefault == true`; client-seeded defaults are otherwise read-only.
- A member can never create a document attributed to the other member.

## Update and delete access (edit-own)

- Update/delete allowed only when `resource.data.ownerId == request.auth.uid`.
- Default categories cannot be updated or deleted by anyone.
- Household membership (`memberUids`), `createdBy`, and base-currency history must not be rewritable by ordinary member updates.

## Household creation and join

- A signed-in user can create a household only with `memberUids == [request.auth.uid]` and `createdBy == request.auth.uid`.
- The second member joins through an email-bound, single-use invite:
  - The invite contains the household ID, the invited email, and an active/used flag.
  - A join update is allowed only when the household currently has exactly one member, the authenticated user's email matches the invite, the invite is active, and the resulting `memberUids` equals the existing UID plus the requesting UID.
  - The same operation marks the invite used and creates the member profile document.
- Once `memberUids` has two entries, no further join/update may add a member. Third-member attempts fail in rules, not just in the app.

## Household settings

- Both members may read household settings.
- Creating/updating the invite is owner-limited to an existing member; the invite email is fixed for its lifetime.
- The base currency may be set at creation; once `activityStartedAt` is set, base-currency updates are denied.
- Member profile documents are writable only by their own member (`uid == request.auth.uid`) and readable by both members.

## Validation constraints enforced (where feasible in rules)

- `amountMinor`, `openingBalanceMinor`, `limitMinor`, `targetMinor`, `balanceMinor` > 0 where applicable; payment amount ≤ loan balance is enforced in the client transaction (rules can check positivity only).
- `ownerId` matches the authenticated UID on create.
- Enum fields are one of the supported values (`INR`, `CAD`, `EUR`; income/expense; account types; statuses).
- Dates and timestamps are present; payment dates not in the future is validated client-side.
- Referential integrity (category/account existence, deletion-in-use guards, unique names) is enforced in the app before write; rules enforce ownership, membership, and identity.

## Denied by default

- Any path not explicitly matched is denied.
- No client may write `createdAt`/`updatedAt` with stale or arbitrary values where server timestamps are required.
- No delete of the household document in v1.

## Test requirements

Security-rules tests (Emulator Suite or rules-unit-testing) must cover at least:

1. Member A can read all household data.
2. Member B can read all household data.
3. A non-member cannot read any household data.
4. Member A cannot update or delete Member B's transaction/account/budget/goal/loan.
5. Member B cannot create a document with `ownerId` = Member A.
6. A third authenticated user cannot join a full household.
7. An invite cannot be reused after the second member joins.
8. Default categories cannot be edited or deleted.
9. Base currency cannot change after activity starts.
10. Unauthenticated reads/writes are denied.
