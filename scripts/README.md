# MoneyFlo free-signing refresh

The free Apple Personal Team signature expires after **7 days**. These scripts automate the rebuild → re-sign → reinstall cycle.

## One-click refresh

Double-click:

```
RefreshMoneyFlo.command
```

It rebuilds and reinstalls on the connected iPhone immediately. The first time, macOS may ask for permission to run the `.command` file.

## Automatic daily check

```bash
cd /Users/parvathijoshi/Documents/PersonalProjects/MoneyFlo
./scripts/install-refresh-agent.sh
```

This installs a user LaunchAgent that checks **daily at 09:00**. It only refreshes when the last successful refresh is at least 6 days old, and only if a physical iPhone is connected and unlocked.

- Log: `~/Library/Logs/MoneyFloRefresh.log`
- State: `.refresh-last-success`
- Force a refresh now: `./scripts/refresh-moneyflo.sh --force`
- Remove the agent: `./scripts/uninstall-refresh-agent.sh`

## Requirements

- The iPhone must be paired, connected (USB or Wi-Fi debugging), unlocked, and trusted.
- The Mac must be awake and logged in, with the login keychain unlocked.
- Xcode must still be signed into the Apple ID that owns team `PY9K896374`.
- The project must contain the `ENABLE_PREVIEWS: NO` setting (it does). That avoids the `errSecInternalComponent` failure on the preview helper.

If the phone isn’t connected when the agent runs, it logs a note and tries again the next day. If the Mac is asleep at 09:00, launchd should run the job when it wakes.

## If the build fails with `errSecInternalComponent`

The login keychain was probably locked. Log in to the Mac, unlock the keychain, and run:

```bash
cd /Users/parvathijoshi/Documents/PersonalProjects/MoneyFlo
./scripts/refresh-moneyflo.sh --force
```

## Husband’s phone

This automation only works on a Mac that can see his iPhone. If he has a Mac:

1. Copy this project to his Mac.
2. In `project.yml`, change `DEVELOPMENT_TEAM` to his free Personal Team ID.
3. Run the app once from Xcode, then install the LaunchAgent there.

If he only has Windows or no computer, this cannot automate his phone; use AltStore/Sideloadly on Windows, or switch him to the PWA or a paid TestFlight build.

## Note about the widget

The current personal build is app-only because the free profile could not include the widget’s App Group entitlement. The widget configuration is backed up in:

- `project.widget-backup.yml`
- `MoneyFlo/MoneyFlo.widget-entitlements.backup`

Restoring the widget will require a signing profile that supports the App Group (paid Apple Developer Program, or a team-specific app group if the free team accepts it).
