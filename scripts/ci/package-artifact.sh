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

zip_path="$out_dir/${base_name}.zip"
ditto -c -k --keepParent "$app_path" "$zip_path"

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
