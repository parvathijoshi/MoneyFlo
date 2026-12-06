#!/bin/zsh
cd "$(dirname "$0")"
./scripts/refresh-moneyflo.sh --force
echo
read -k 1 "?Press any key to close…"
