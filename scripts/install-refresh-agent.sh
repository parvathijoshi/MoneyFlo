#!/bin/zsh
# Install a user LaunchAgent that checks once a day and re-signs MoneyFlo
# when the 6-day refresh window is due and the iPhone is connected.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
AGENT_LABEL="com.parvathijoshi.moneyflo.refresh"
PLIST="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"
LOG="$HOME/Library/Logs/MoneyFloRefresh.log"
STATE="$ROOT/.refresh-last-success"

mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
touch "$LOG"

# Treat the current installation as fresh when installing the agent.
if [[ ! -f "$STATE" ]]; then
  date +%s > "$STATE"
fi

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$AGENT_LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/zsh</string>
    <string>$ROOT/scripts/refresh-moneyflo.sh</string>
  </array>
  <key>StartCalendarInterval</key>
  <dict>
    <key>Hour</key>
    <integer>9</integer>
    <key>Minute</key>
    <integer>0</integer>
  </dict>
  <key>StandardOutPath</key>
  <string>$LOG</string>
  <key>StandardErrorPath</key>
  <string>$LOG</string>
  <key>ProcessType</key>
  <string>Background</string>
</dict>
</plist>
EOF

launchctl bootout "gui/$(id -u)" "$PLIST" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"

echo "Installed $AGENT_LABEL."
echo "It checks daily at 09:00 and refreshes only when due."
echo "Log: $LOG"
echo "Force a refresh now: $ROOT/RefreshMoneyFlo.command"
