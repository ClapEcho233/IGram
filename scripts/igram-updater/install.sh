#!/bin/bash
set -euo pipefail

export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

updater_dir="$(cd "$(dirname "$0")" && pwd)"
github_repo="${IGRAM_UPDATER_REPO:-ClapEcho233/IGram}"
app_path="${IGRAM_APP_PATH:-/Applications/Telegram.app}"
support_dir="$HOME/Library/Application Support/IGramUpdater"
label="app.igram.updater"
plist="$HOME/Library/LaunchAgents/$label.plist"
log_file="$HOME/Library/Logs/IGramUpdater.log"
interval="${IGRAM_UPDATER_INTERVAL:-900}"
keychain_service="IGramUpdater"
keychain_account="artifact-password"

for tool in gh 7z ditto codesign plutil; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "Missing $tool" >&2
        exit 1
    fi
done
if ! gh auth status >/dev/null 2>&1; then
    echo "gh is not signed in; run: gh auth login" >&2
    exit 1
fi
if [ -z "$(security find-identity -v -p codesigning | awk '/Apple Development/ { print $2; exit }')" ]; then
    echo "No Apple Development signing identity in the Keychain" >&2
    exit 1
fi

if [ "${1:-}" = "--reset-password" ] || ! security find-generic-password -s "$keychain_service" -a "$keychain_account" >/dev/null 2>&1; then
    echo "Enter the ARTIFACT_PASSWORD secret of $github_repo (stored in your login Keychain):"
    security add-generic-password -U -s "$keychain_service" -a "$keychain_account" -l "IGram artifact password" -w
fi

mkdir -p "$support_dir" "$(dirname "$plist")" "$(dirname "$log_file")"
if [ ! -f "$support_dir/installed-commit" ] && [ -d "$app_path" ] \
    && ! plutil -extract IGramCommit raw "$app_path/Contents/Info.plist" >/dev/null 2>&1; then
    latest="$(gh api "repos/$github_repo/actions/workflows/build.yml/runs?branch=master&status=success&per_page=1" --jq '.workflow_runs[0].head_sha // empty')"
    if [ -n "$latest" ]; then
        echo "$latest" > "$support_dir/installed-commit"
        echo "Assuming $app_path is the latest build ${latest:0:8}; run update.sh --force to reinstall it."
    fi
fi

cat > "$plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$label</string>
    <key>ProgramArguments</key>
    <array>
        <string>/bin/bash</string>
        <string>$updater_dir/update.sh</string>
    </array>
    <key>EnvironmentVariables</key>
    <dict>
        <key>IGRAM_APP_PATH</key>
        <string>$app_path</string>
        <key>IGRAM_UPDATER_REPO</key>
        <string>$github_repo</string>
    </dict>
    <key>StartInterval</key>
    <integer>$interval</integer>
    <key>RunAtLoad</key>
    <true/>
    <key>ProcessType</key>
    <string>Background</string>
    <key>StandardOutPath</key>
    <string>$log_file</string>
    <key>StandardErrorPath</key>
    <string>$log_file</string>
</dict>
</plist>
EOF
plutil -lint "$plist" >/dev/null

launchctl bootout "gui/$(id -u)/$label" >/dev/null 2>&1 || true
launchctl bootstrap "gui/$(id -u)" "$plist"
echo "IGram updater installed: checks every $((interval / 60)) minutes, log at $log_file"
