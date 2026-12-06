# Feature Specification: Private Money Chat

**Feature Branch**: `003-money-chat`

**Created**: 2026-12-06

**Status**: Draft

**Input**: User description: "Add a small chat window where the users can upload receipts, open the camera, or just send a message for expenses or salary and it will mark appropriately." Settled design: private per-member chat, Firestore owner-only sync, local-only receipt images, on-device parsing, confirm-before-save, floating/toolbar entry point, persisted chat with last 50 messages and load-more, last-used account, keyword categories, pending-confirmation dot, swipe-delete and clear-chat.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Log money by talking (Priority: P1)

As a member, I want to type "spent 20 on groceries" or "salary 2500" and see a pre-filled transaction card, so I can log money without navigating a form.

**Why this priority**: The chat is only useful if a natural sentence becomes an accurate ledger entry.

**Independent Test**: Send "spent 20 on groceries", confirm the card, and verify a $20 expense with a groceries category and the last-used account appears in the shared ledger.

**Acceptance Scenarios**:

1. **Given** a signed-in member, **When** they send a message containing an amount and an expense word, **Then** a confirm card appears with an expense amount, keyword-matched category, last-used account, and today's date.
2. **Given** a message containing salary/paycheck/income words, **When** it is parsed, **Then** the card defaults to income and an income category.
3. **Given** a confirm card, **When** the member taps Confirm, **Then** the transaction is created in the shared ledger and the card says Logged.
4. **Given** a card with wrong defaults, **When** the member changes the type, amount, category, or account and confirms, **Then** the edited values are saved.
5. **Given** a message with no amount, **Then** it stays a plain chat message with no confirm card.
6. **Given** the member dismisses a card, **Then** no transaction is created and the card is marked passed.

---

### User Story 2 - Snap a receipt (Priority: P2)

As a member, I want to take a photo or choose a receipt image, so the app can read the merchant, total, and date and offer a pre-filled expense.

**Why this priority**: Receipt capture is the fastest path for real purchases and reduces typing.

**Independent Test**: Attach a receipt with a readable total, confirm the card, and verify the amount, merchant description, and category.

**Acceptance Scenarios**:

1. **Given** camera access, **When** the member captures a receipt, **Then** the image is stored only on that device and a receipt message appears in the private chat.
2. **Given** a receipt image, **When** OCR finds a total, **Then** the confirm card uses that total; otherwise the amount is blank and the member can fill it.
3. **Given** a receipt on another device, **When** the chat syncs, **Then** the message shows that the receipt image is on the original device.
4. **Given** OCR text, **When** no category keyword matches, **Then** the first expense category is selected and remains editable.

---

### User Story 3 - A private, persistent money chat (Priority: P3)

As a member, I want my chat and receipts private from my partner but available on my own account, so I can talk money without sharing the conversation.

**Why this priority**: Privacy is the product boundary: transactions are shared, conversations are not.

**Independent Test**: Send messages and receipts on one member's account, sign in as the partner, and verify the partner cannot read the chat.

**Acceptance Scenarios**:

1. **Given** member A's chat, **When** member B opens their own chat, **Then** they see only their own messages and receipts.
2. **Given** member A's chat message, **When** member B attempts to read the Firestore chat path, **Then** the security rules deny it.
3. **Given** a chat-created transaction, **When** member B opens the shared ledger, **Then** the transaction is visible even though the chat message is not.
4. **Given** a relaunch or a replacement phone, **When** the member signs in, **Then** their chat messages return (receipt images remain device-local).
5. **Given** a chat with more than 50 messages, **When** the member loads older messages, **Then** the previous page appears without duplicates.

---

### User Story 4 - Keep the conversation clean (Priority: P4)

As a member, I want to delete my own messages and clear the chat without affecting logged transactions.

**Independent Test**: Delete a message and clear the chat; verify the ledger is unchanged and the local receipt file is removed.

**Acceptance Scenarios**:

1. **Given** a message, **When** the member swipes to delete it, **Then** the message and its local receipt are removed; any logged transaction remains.
2. **Given** a chat with many messages, **When** the member clears the chat, **Then** all messages and local receipt files are removed; logged transactions remain.
3. **Given** a pending card, **When** the member deletes its message, **Then** no transaction is created.

### Edge Cases

- No accounts exist yet: the card explains that a stash must be created first and blocks confirmation.
- No camera is available: the camera button is disabled; the photo picker still works.
- OCR fails or returns no total: the receipt message is still saved and the card starts with a blank amount.
- Multiple amounts in one message: the parser prefers the amount next to a money word, otherwise the largest.
- A message with a very large amount or a date-like number: the amount remains editable before confirmation.
- The member signs out: chat state and local receipt metadata are cleared from the session.

## Requirements *(mandatory)*

- **FR-001**: The chat MUST be private per member and stored under the member's own household path, readable and writable only by that member.
- **FR-002**: Chat-created transactions MUST enter the normal shared household ledger and be attributed to the sender.
- **FR-003**: Receipt images MUST be stored locally on the capturing device and MUST NOT sync to the partner or other devices.
- **FR-004**: The chat MUST offer a floating or toolbar entry point that opens a sheet.
- **FR-005**: The composer MUST support free text, camera capture, photo-library selection, and Log expense / Log income quick chips.
- **FR-006**: On-device parsing MUST detect amounts, income vs expense, a keyword-matched category, the last-used account, and today's date.
- **FR-007**: A confirm card MUST be shown before any transaction is created; the member MUST be able to edit type, amount, category, and account.
- **FR-008**: Confirming MUST create the transaction, update the card to Logged, and store the transaction reference on the chat message.
- **FR-009**: Dismissing a card MUST not create a transaction.
- **FR-010**: Receipt OCR MUST use on-device Vision and MUST NOT send receipt text or images to a third party.
- **FR-011**: The chat MUST persist the last 50 messages and offer load-more pagination.
- **FR-012**: The chat MUST show a pending-confirmation dot when a card is waiting for Confirm.
- **FR-013**: The member MUST be able to delete their own messages and clear the chat; logged transactions MUST remain.
- **FR-014**: Deleting a message or clearing the chat MUST remove the local receipt file.
- **FR-015**: A chat message without a parsed amount MUST remain a plain message with no card.
- **FR-016**: The chat MUST work offline for viewing and composing; sync follows the existing offline-first behavior.
- **FR-017**: The chat MUST use the active theme's palette and copy, with no hardcoded gendered wording.
- **FR-018**: Firestore security rules MUST deny all reads and writes to another member's chat path.

### Key Entities

- **Chat Message**: Private per-member message with text, kind (text/receipt), local receipt filename, parsed draft, and action status.
- **Chat Transaction Draft**: Type, amount, account, category, date, and description parsed from a message or receipt.
- **Receipt Image**: A local-only JPEG, downscaled to 1600px, stored per member and deleted with its message.

## Success Criteria *(mandatory)*

- **SC-001**: A member can log a routine expense from a sentence in under 15 seconds.
- **SC-002**: A receipt with a clear total produces a correct pre-filled card in under 5 seconds on a simulator.
- **SC-003**: 100% of chat paths are inaccessible to the other member in security checks.
- **SC-004**: 100% of confirmed cards create a transaction that reconciles with the shared ledger.
- **SC-005**: Deleting or clearing chat produces zero changes to the ledger.
- **SC-006**: The chat remains usable offline and syncs without duplicates when connectivity returns.
- **SC-007**: Both themes render the same chat structure with only palette and copy differences.
- **SC-008**: Receipt images never appear on the other member's device.

## Assumptions

- The household remains two members with the existing ownership rules.
- Chat messages are private; the transactions they create are shared and visible to both members.
- Receipt images are local-only by design; cross-device image sync is out of scope.
- On-device Vision OCR and keyword parsing are sufficient for the first version; cloud AI is out of scope.
- The chat is a private assistant thread, not a partner-to-partner messaging feature.
- Camera capture requires an iOS device with a camera; the simulator uses the photo picker.
- The chat follows the same free-tier constraints as the rest of the app.
