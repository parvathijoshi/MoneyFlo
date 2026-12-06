# Tasks: Private Money Chat

**Input**: [spec.md](./spec.md)

## Phase 1: Data and Runtime

- [x] T001 Add `ChatMessage`, `ChatMessageKind`, `ChatActionStatus`, and `ChatTransactionDraft` models.
- [x] T002 Add `memberChats/{uid}/messages` Firestore paths, owner-only security rules, session save/delete/fetch methods, and a last-50 listener.
- [x] T003 Add `AppEnvironment` chat state, send/confirm/dismiss/delete/clear/pagination methods, last-used account persistence, and pending-confirmation state.

## Phase 2: Parsing and Receipts

- [x] T004 Add `MoneyChatParser` for amount, income/expense, keyword category, account, and description detection.
- [x] T005 Add `ReceiptScanner` using on-device Vision OCR for merchant, total, and date.
- [x] T006 Add `ChatReceiptStore` for local JPEG storage, downscaling, loading, and deletion.

## Phase 3: UI

- [x] T007 Build `MoneyChatView` with a private message list, confirm cards, composer, quick chips, camera, photo picker, clear-chat, and swipe delete.
- [x] T008 Add the toolbar chat entry point with the pending-confirmation dot.
- [x] T009 Add camera usage description and QA `MONEYFLO_OPEN_SCREEN=chat` hook.
- [x] T010 Theme the chat with Blush/Neon Syndicate palettes and copy.

## Phase 4: Validation

- [x] T011 Add `MoneyChatUITests` for send, parse, confirm, and logged state.
- [ ] T012 Test receipt OCR and camera/photo paths on a physical device.
- [ ] T013 Add Firestore rules tests for the private chat path.
- [ ] T014 Test offline composing, relaunch sync, and load-more pagination.
