# MoneyFlo PWA

The web version of MoneyFlo, sharing the same Firebase project (`moneyflo-household`)
and Firestore schema as the native iOS app. A household created on either app is
visible in the other.

**Live app:** https://moneyflo-household.web.app

## What it includes

- Email/password sign-in and household create/join with an invite code
- Accounts, multi-currency balances, transfers, and account activity
- Dashboard and Stashes respect the selected Me / Partner / Household scope
- PDF credit/debit statement import with review, auto-categorization, and duplicate detection
- Transactions, monthly budgets, summaries, goals, loans, bills, and receivables
- Per-member Blush / Neon Syndicate theme, display currency, and reminders setting
- Private per-member Money Chat with text parsing, receipt photo/camera capture,
  on-device OCR (Tesseract.js), confirm-before-save, and receipts stored only in
  that device's IndexedDB
- Installable PWA with an app-shell service worker and first-load offline caching
- Firestore persistent IndexedDB cache, so the last synced data is readable offline

## Local development

```bash
cd web
npm install
npm run dev          # http://localhost:5173
npm run build        # typecheck + production build into web/dist
npm run preview      # serve the production build on http://localhost:4173
```

## Deploy

From the repository root (Firebase CLI signed in to `moneyflo-household`):

```bash
cd web && npm run build
cd ..
firebase deploy --only hosting,firestore:rules
```

`firebase.json` serves `web/dist`, rewrites app routes to `index.html`, and marks
`index.html` / `sw.js` as `no-cache` so new releases are picked up promptly.
Hashed assets are cached immutably.

## Sharing with a partner

1. The first member signs in and creates the household (or signs in with the
   account already used in the native app).
2. Open **More → The Crib / Vibe Settings → Invite your partner**, enter the
   partner's email, and send them the **invite code**.
3. The partner opens the live URL, taps **Create account**, then **Join**, and
   enters the invite code, their name, display currency, and theme.
4. Both members now see shared accounts/transactions while each keeps their own
   private chat and profile.

The invite is tied to the exact email address and can be used once.

## Install on iPhone

1. Open the live URL in **Safari**.
2. Tap **Share → Add to Home Screen → Add**.
3. Launch MoneyFlo from the home screen; it opens full-screen.

On Android/Chrome use the install prompt or **⋮ → Install app**.

## Install on a computer

Chrome/Edge: open the live URL and use the install icon in the address bar.
macOS Safari: **File → Add to Dock** (Safari 17+).

## Notes and limits

- Receipt images never leave the device. OCR runs in the browser; the first
  receipt download of the OCR engine may take a few seconds.
- PDF statements are parsed in the browser and are never uploaded. Scanned,
  image-only PDFs are not supported yet; export a text-based PDF from the bank.
- A receipt uploaded on one phone appears as a placeholder on another phone.
- Native-only features (widgets, iOS local notifications) are not part of the PWA.
  The reminders toggle is synced, but the web app does not schedule iOS
  notifications.
- The PWA uses the same Firestore security rules as the native app. Private chat
  messages are readable only by the member whose UID owns the chat path.
- Deleting an expense is restricted to the owner of the account the expense
  belongs to. Viewing the Household scope does not grant deletion rights over a
  partner's account.


