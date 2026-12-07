#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"

free_gb() {
    df -g "$HOME" | awk 'NR == 2 { print $4 }'
}

df -h "$HOME"
TELEGRAM_MIN_FREE_GB="${TELEGRAM_MIN_FREE_GB:-45}" bash "$root/buildbox/free-disk.sh" --best-effort

target_gb="${CI_TARGET_FREE_GB:-55}"
if [ "$(free_gb)" -lt "$target_gb" ]; then
    selected_real=""
    if [ -n "${XCODE_APP:-}" ] && [ -e "$XCODE_APP" ]; then
        selected_real="$(cd "$XCODE_APP" && pwd -P)"
    fi
    for app in /Applications/Xcode*.app; do
        [ -e "$app" ] || continue
        [ ! -L "$app" ] || continue
        app_real="$(cd "$app" && pwd -P)"
        if [ -n "$selected_real" ] && [ "$app_real" = "$selected_real" ]; then
            continue
        fi
        sudo rm -rf "$app" || true
    done
fi

if [ "$(free_gb)" -lt "$target_gb" ]; then
    xcrun simctl delete all >/dev/null 2>&1 || true
    sudo rm -rf /Users/runner/Library/Android /usr/local/share/dotnet || true
fi

df -h "$HOME"
