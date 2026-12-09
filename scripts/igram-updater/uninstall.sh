#!/bin/bash
set -euo pipefail

label="app.igram.updater"
plist="$HOME/Library/LaunchAgents/$label.plist"

launchctl bootout "gui/$(id -u)/$label" >/dev/null 2>&1 || true
rm -f "$plist"
rm -rf "$HOME/Library/Application Support/IGramUpdater/staged" "$HOME/Library/Application Support/IGramUpdater/work"

if [ "${1:-}" = "--forget-password" ]; then
    security delete-generic-password -s IGramUpdater -a artifact-password >/dev/null 2>&1 || true
fi
echo "IGram updater removed"
