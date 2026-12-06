#!/bin/zsh
# Rebuild, re-sign, and reinstall MoneyFlo on the connected iPhone.
# The free Apple Personal Team provisioning profile lasts 7 days.
# This script only refreshes when the current signature is nearly due,
# unless --force is passed.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

BUNDLE_ID="com.parvathijoshi.moneyflo"
SCHEME="MoneyFlo"
DERIVED="$ROOT/.build-device"
APP="$DERIVED/Build/Products/Debug-iphoneos/MoneyFlo.app"
STATE="$ROOT/.refresh-last-success"
LOG_DIR="$HOME/Library/Logs"
LOG="$LOG_DIR/MoneyFloRefresh.log"
RETRY_AFTER_DAYS=6
FORCE=0

[[ "${1:-}" == "--force" ]] && FORCE=1

mkdir -p "$LOG_DIR"
touch "$LOG"

log() {
  printf '%s  %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG"
}

notify() {
  /usr/bin/osascript -e "display notification \"$1\" with title \"MoneyFlo refresh\"" >/dev/null 2>&1 || true
}

# Skip if a successful refresh is still fresh.
if [[ "$FORCE" -eq 0 && -f "$STATE" ]]; then
  LAST="$(stat -f %m "$STATE" 2>/dev/null || echo 0)"
  NOW="$(date +%s)"
  AGE_DAYS=$(( (NOW - LAST) / 86400 ))
  if (( AGE_DAYS < RETRY_AFTER_DAYS )); then
    log "Not due yet: last refresh was ${AGE_DAYS} day(s) ago."
    exit 0
  fi
fi

# Find the connected physical iPhone. Override with DEVICE_UDID if needed.
TMP_JSON="$(mktemp -t moneyflo-devices.XXXXXX.json)"
trap 'rm -f "$TMP_JSON"' EXIT
xcrun devicectl list devices --json-output "$TMP_JSON" --quiet >/dev/null 2>&1 || true

DETECTED_UDID="$(python3 -I - "$TMP_JSON" <<'PY'
import json, sys
try:
    data = json.load(open(sys.argv[1]))
except Exception:
    sys.exit(0)
for device in data.get("result", {}).get("devices", []):
    properties = device.get("properties", {})
    hardware = properties.get("hardware", {})
    connection = properties.get("connection", {})
    if (
        hardware.get("reality") == "physical"
        and hardware.get("platform") == "iOS"
        and connection.get("state") == "connected"
    ):
        print(hardware.get("udid") or device.get("identifier", ""))
        break
PY
)"

UDID="${DEVICE_UDID:-$DETECTED_UDID}"
if [[ -z "$UDID" ]]; then
  log "No connected physical iPhone found. Connect and unlock the iPhone, then retry."
  notify "Connect and unlock your iPhone to refresh MoneyFlo."
  exit 0
fi

log "Refreshing MoneyFlo for device $UDID."

if ! xcodebuild \
  -project MoneyFlo.xcodeproj \
  -scheme "$SCHEME" \
  -destination "platform=iOS,id=$UDID" \
  -allowProvisioningUpdates \
  -derivedDataPath "$DERIVED" \
  ENABLE_PREVIEWS=NO \
  build >> "$LOG" 2>&1; then
  log "Build failed. See $LOG for details."
  notify "MoneyFlo refresh failed. Check the log."
  exit 1
fi

if [[ ! -d "$APP" ]]; then
  log "Built app not found at $APP."
  notify "MoneyFlo refresh failed. Check the log."
  exit 1
fi

if ! xcrun devicectl device install app --device "$UDID" "$APP" >> "$LOG" 2>&1; then
  log "Install failed. Is the iPhone unlocked and trusted?"
  notify "MoneyFlo install failed. Unlock the iPhone and retry."
  exit 1
fi

xcrun devicectl device process launch --device "$UDID" "$BUNDLE_ID" >> "$LOG" 2>&1 || true

date +%s > "$STATE"
log "Refresh complete. Signature renewed for 7 days."
notify "MoneyFlo re-signed and reinstalled."
