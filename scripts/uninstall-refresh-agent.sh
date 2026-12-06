#!/bin/zsh
set -euo pipefail

AGENT_LABEL="com.parvathijoshi.moneyflo.refresh"
PLIST="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"

launchctl bootout "gui/$(id -u)" "$PLIST" 2>/dev/null || true
rm -f "$PLIST"
echo "Removed $AGENT_LABEL."
