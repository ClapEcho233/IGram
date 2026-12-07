#!/bin/bash
set -euo pipefail

if [ -z "${MACOS_CERTIFICATE_P12_BASE64:-}" ] || [ -z "${MACOS_CERTIFICATE_PASSWORD:-}" ] || [ -z "${APPLE_TEAM_ID:-}" ]; then
    echo "MACOS_CERTIFICATE_P12_BASE64, MACOS_CERTIFICATE_PASSWORD, and APPLE_TEAM_ID are all required" >&2
    exit 1
fi

temp_dir="${RUNNER_TEMP:-/tmp}"
keychain_path="$temp_dir/build-igram.keychain-db"
cert_path="$temp_dir/build-igram.p12"
keychain_password="$(openssl rand -base64 32)"

trap 'rm -f "$cert_path"' EXIT

printf '%s' "$MACOS_CERTIFICATE_P12_BASE64" | base64 --decode > "$cert_path"

security delete-keychain "$keychain_path" >/dev/null 2>&1 || true
security create-keychain -p "$keychain_password" "$keychain_path"
security set-keychain-settings -lut 21600 "$keychain_path"
security unlock-keychain -p "$keychain_password" "$keychain_path"
security import "$cert_path" -P "$MACOS_CERTIFICATE_PASSWORD" -A -t cert -f pkcs12 -k "$keychain_path"
rm -f "$cert_path"
security set-key-partition-list -S apple-tool:,apple:,codesign: -k "$keychain_password" "$keychain_path" >/dev/null

existing_keychains=()
while IFS= read -r line; do
    cleaned="$(printf '%s' "$line" | sed -e 's/^[[:space:]]*"//' -e 's/"[[:space:]]*$//')"
    if [ -n "$cleaned" ] && [ "$cleaned" != "$keychain_path" ]; then
        existing_keychains+=("$cleaned")
    fi
done < <(security list-keychains -d user)

security list-keychains -d user -s "$keychain_path" "${existing_keychains[@]}"
security default-keychain -d user -s "$keychain_path"

identities="$(security find-identity -v -p codesigning "$keychain_path")"
echo "$identities"
if ! printf '%s\n' "$identities" | grep -q "Apple Development"; then
    echo "No Apple Development signing identity found in imported certificate" >&2
    exit 1
fi
