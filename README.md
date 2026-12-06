# MoneyFlo

A private household money app for two people.

MoneyFlo combines a shared ledger, per-member profiles and budgets, savings
goals, loans, bills, receivables, multi-currency accounts, and a private
per-member Money Chat that can turn a sentence or a receipt into a confirmed
ledger entry.

**Live PWA:** https://moneyflo-household.web.app

## Two apps, one household

- **Native iOS app** (`MoneyFlo/`) — SwiftUI, Firebase Auth + Cloud Firestore,
  WidgetKit, App Groups, Vision receipt OCR.
- **PWA** (`web/`) — React 19 + TypeScript + Vite, Firebase JS SDK, installable
  service worker, IndexedDB receipt storage, browser OCR.

Both clients read and write the same Firestore schema under
`households/{householdID}`, so the native app and the PWA stay in sync.

## Feature highlights

- Create a household or join one with a single-use email invite
- Shared accounts with CAD / EUR / INR support and locked exchange rates
- Income and expense tracking, transfers, budgets, and monthly summaries
- PDF credit/debit statement import with review and auto-categorization
- Savings goals and contributions, loan payoff planning, bills, receivables
- Blush and Neon Syndicate themes with per-member preference and copy
- Private Money Chat: natural-language parsing, receipt camera/photo capture,
  on-device OCR, confirm-before-save, and device-local receipt images
- Installable PWA with offline app shell and Firestore offline cache

## Run the PWA

```bash
cd web
npm install
npm run dev
```

Open http://localhost:5173.

Production build:

```bash
npm run build
npm run preview
```

See [`web/README.md`](web/README.md) for deployment, invite sharing, and
installation instructions.

## Run the iOS app

Requirements: Xcode, XcodeGen, and an Apple development team for signing.

```bash
xcodegen generate
open MoneyFlo.xcodeproj
```

Select the `MoneyFlo` scheme and run on a simulator or a trusted device.
The project uses the Firebase project `moneyflo-household`.

## Firebase

- Rules: [`firestore.rules`](firestore.rules)
- Indexes: [`firestore.indexes.json`](firestore.indexes.json)
- Hosting: [`firebase.json`](firebase.json), serving `web/dist`

Deploy from the repository root:

```bash
cd web && npm run build && cd ..
firebase deploy --only hosting,firestore:rules
```

Firebase web configuration is public client configuration (as with every
Firebase web app); access is controlled by Firebase Auth and Firestore rules.

## Privacy

- Chat is path-scoped per member: `households/{id}/memberChats/{uid}/messages`.
- Receipt images never leave the device that captured them; only parsed text
  and the pending/confirmed ledger draft sync.
- Household data is readable only by its two members.
