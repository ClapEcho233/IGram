#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

configuration="${CONFIGURATION:-Release}"
app_path="$root/build/DD/Build/Products/$configuration/Telegram.app"
if [ ! -d "$app_path" ]; then
    echo "App bundle not found at $app_path" >&2
    exit 1
fi

short_sha="$(git rev-parse --short=8 HEAD)"
base_name="IGram-${short_sha}-${configuration}"
out_dir="$root/build/artifacts"
rm -rf "$out_dir"
mkdir -p "$out_dir"

stage_dir="$root/build/igram-package"
rm -rf "$stage_dir"
mkdir -p "$stage_dir"
packaged_app="$stage_dir/IGram.app"
ditto "$app_path" "$packaged_app"

info_plist="$packaged_app/Contents/Info.plist"
plutil -replace CFBundleName -string IGram "$info_plist"
plutil -replace CFBundleDisplayName -string IGram "$info_plist"
plutil -replace IGramCommit -string "$(git rev-parse HEAD)" "$info_plist"
plutil -replace IGramRepository -string "${GITHUB_REPOSITORY:-ClapEcho233/IGram}" "$info_plist"

updater_dir="$packaged_app/Contents/Resources/IGramUpdater"
mkdir -p "$updater_dir/entitlements"
cp scripts/igram-updater/update.sh "$updater_dir/update.sh"
cp scripts/ci/sign-local.sh "$updater_dir/sign-local.sh"
cp Telegram-Mac/Telegram-Mac.entitlements TelegramShare/TelegramShare.entitlements "$updater_dir/entitlements/"
for entitlements in Telegram-Mac/*/*.entitlements; do
    name="$(basename "$entitlements" .entitlements)"
    if [ "$(dirname "$entitlements")" = "Telegram-Mac/$name" ]; then
        cp "$entitlements" "$updater_dir/entitlements/"
    fi
done

zip_path="$out_dir/${base_name}.zip"
ditto -c -k --keepParent "$packaged_app" "$zip_path"
rm -rf "$stage_dir"

if [ -n "${ARTIFACT_PASSWORD:-}" ]; then
    archive_path="$out_dir/${base_name}.7z"
    7z a -t7z -mx=0 "-p${ARTIFACT_PASSWORD}" -mhe=on "$archive_path" "$zip_path" >/dev/null
    rm -f "$zip_path"
    encrypted="true"
else
    if [ -n "${TELEGRAM_API_ID:-}" ] || [ -n "${TELEGRAM_API_HASH:-}" ]; then
        echo "Refusing to package unencrypted artifact with injected API credentials" >&2
        exit 1
    fi
    archive_path="$zip_path"
    encrypted="false"
fi

ls -lh "$archive_path"

if [ -n "${GITHUB_OUTPUT:-}" ]; then
    {
        echo "artifact_name=$base_name"
        echo "artifact_path=$archive_path"
        echo "encrypted=$encrypted"
    } >> "$GITHUB_OUTPUT"
fi
