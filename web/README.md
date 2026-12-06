# MoneyFlo PWA

The web version of MoneyFlo, sharing the same Firebase project (`moneyflo-household`)
and Firestore schema as the native iOS app. A household created on either app is
visible in the other.

**Live app:** https://moneyflo-household.web.app

## What it includes

- Email/password or Google sign-in and household create/join with an invite code
- Accounts, multi-currency balances, transfers, and account activity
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
   partner's email, and send them the **household ID** and **invite code**.
3. The partner opens the live URL, taps **Create account**, then **Join**, and
   enters the household ID, invite code, their name, display currency, and theme.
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
- A receipt uploaded on one phone appears as a placeholder on another phone.
- Native-only features (widgets, iOS local notifications) are not part of the PWA.
  The reminders toggle is synced, but the web app does not schedule iOS
  notifications.
- The PWA uses the same Firestore security rules as the native app. Private chat
  messages are readable only by the member whose UID owns the chat path.


## Google sign-in setup

The web app includes a **Continue with Google** button, but Google sign-in must
be enabled once in the Firebase project:

1. Firebase Console → **Authentication → Sign-in method → Google → Enable**,
   choose a support email, and save.
2. Firebase Console → **Authentication → Settings → Authorized domains** — add
   `parvathijoshi.github.io` for the GitHub Pages site. `localhost`,
   `moneyflo-household.firebaseapp.com`, and `moneyflo-household.web.app` are
   normally already present.
3. If Google Cloud asks you to configure the OAuth consent screen, choose
   **External**, fill in the app name/support email, and add your Google
   accounts as test users (or publish the app).

A Google-created account has no password. To also sign in with the native iOS
app, open **Settings → Sign-in password** in the web app and create one.

### iPhone Home Screen limitation

Google blocks OAuth inside the iOS Home Screen web app, so Google sign-in cannot
return a session to an installed PWA. Open the site in **Safari**, sign in with
Google, create a password under **Settings → Sign-in password**, then use
email/password in the installed Home Screen app. Email/password works directly
inside the installed app.
