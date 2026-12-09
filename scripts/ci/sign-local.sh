#!/bin/bash
set -euo pipefail

app_path="${1:-}"
identity="${2:-}"

if [ -z "$app_path" ] || [ ! -d "$app_path" ]; then
    echo "usage: $0 /path/to/Telegram.app [signing-identity]" >&2
    exit 2
fi

root="$(cd "$(dirname "$0")/../.." && pwd)"

if [ -z "$identity" ]; then
    identity="$(security find-identity -v -p codesigning | awk '/Apple Development/ { print $2; exit }')"
fi

if [ -z "$identity" ]; then
    echo "No Apple Development signing identity found in Keychain" >&2
    exit 1
fi

team_id="${APPLE_TEAM_ID:-}"
if [ -z "$team_id" ]; then
    team_id="$(security find-certificate -c "Apple Development" -p | openssl x509 -noout -subject | sed -n 's/.*OU=\([A-Z0-9]\{10\}\).*/\1/p')"
fi

if [[ ! "$team_id" =~ ^[A-Z0-9]{10}$ ]]; then
    echo "Could not determine 10-character APPLE_TEAM_ID from certificate; pass APPLE_TEAM_ID=..." >&2
    exit 1
fi

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

entitlements_dir="${IGRAM_ENTITLEMENTS_DIR:-}"
if [ -n "$entitlements_dir" ]; then
    app_entitlements="$entitlements_dir/Telegram-Mac.entitlements"
    share_entitlements="$entitlements_dir/TelegramShare.entitlements"
else
    app_entitlements="$root/Telegram-Mac/Telegram-Mac.entitlements"
    share_entitlements="$root/TelegramShare/TelegramShare.entitlements"
fi

xpc_entitlements() {
    if [ -n "$entitlements_dir" ]; then
        echo "$entitlements_dir/$1.entitlements"
    else
        echo "$root/Telegram-Mac/$1/$1.entitlements"
    fi
}

sed "s/6N38VWS5BX/${team_id}/g" "$app_entitlements" > "$tmp_dir/app.entitlements"
sed "s/6N38VWS5BX/${team_id}/g" "$share_entitlements" > "$tmp_dir/share.entitlements"

xattr -dr com.apple.quarantine "$app_path" 2>/dev/null || true

sign_item() {
    codesign --force --sign "$identity" --timestamp=none "$@"
}

if [ -d "$app_path/Contents/Frameworks/Sparkle.framework" ]; then
    while IFS= read -r nested; do
        sign_item "$nested"
    done < <(find "$app_path/Contents/Frameworks/Sparkle.framework" \( -name '*.xpc' -o -name '*.app' -o -name 'Autoupdate' \) | LC_ALL=C sort -r)
fi

if [ -d "$app_path/Contents/Frameworks" ]; then
    while IFS= read -r dylib; do
        sign_item "$dylib"
    done < <(find "$app_path/Contents/Frameworks" -maxdepth 2 -name '*.dylib' | LC_ALL=C sort)
    while IFS= read -r fw; do
        sign_item "$fw"
    done < <(find "$app_path/Contents/Frameworks" -maxdepth 1 -name '*.framework' | LC_ALL=C sort)
fi

sign_xpc_services() {
    local bundle="$1"
    [ -d "$bundle/Contents/XPCServices" ] || return 0
    for xpc in "$bundle/Contents/XPCServices"/*.xpc; do
        [ -d "$xpc" ] || continue
        name="$(basename "$xpc" .xpc)"
        ent="$(xpc_entitlements "$name")"
        if [ -f "$ent" ]; then
            sign_item --entitlements "$ent" "$xpc"
        else
            sign_item "$xpc"
        fi
    done
}

sign_xpc_services "$app_path"

if [ -d "$app_path/Contents/PlugIns" ]; then
    for appex in "$app_path/Contents/PlugIns"/*.appex; do
        [ -d "$appex" ] || continue
        sign_xpc_services "$appex"
        sign_item --entitlements "$tmp_dir/share.entitlements" "$appex"
    done
fi

sign_item --entitlements "$tmp_dir/app.entitlements" "$app_path"
codesign --verify --deep --strict "$app_path"
echo "Signed $app_path with $identity (Team $team_id)"
