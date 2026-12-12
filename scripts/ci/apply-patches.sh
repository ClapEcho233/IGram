#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

# Upstream now ships its own public Telegram-iOS compatibility patch; it must go in before the IGram hooks.
sh "$root/scripts/prepare-telegram-ios.sh"
bash "$root/scripts/igram-core-patch.sh" apply

if [ "${XCODE_MAJOR:-0}" -ge 27 ]; then
    telegram_core_manifest="$root/submodules/telegram-ios/submodules/TelegramCore/Package.swift"
    if ! grep -q ImplicitStrongCapture "$telegram_core_manifest"; then
        perl -0pi -e 's/\.unsafeFlags\(\["-warnings-as-errors"\]\)/.unsafeFlags([\n                    "-warnings-as-errors",\n                    "-Wwarning", "ImplicitStrongCapture"\n                ])/' "$telegram_core_manifest"
    fi
    bash "$root/scripts/xcode27.sh" apply
    wallet_build="$root/core-xprojects/wallet-engine/wallet-engine/build.sh"
    if ! grep -q 'MACOSX_DEPLOYMENT_TARGET="\$DEPLOYMENT_TARGET" CARGO="\$CARGO_BIN" CARGO_TARGET_DIR="\$ENGINE_CARGO_DIR/xtask"' "$wallet_build"; then
        sed -i '' 's|^CARGO="$CARGO_BIN" CARGO_TARGET_DIR="$ENGINE_CARGO_DIR/xtask"|MACOSX_DEPLOYMENT_TARGET="$DEPLOYMENT_TARGET" CARGO="$CARGO_BIN" CARGO_TARGET_DIR="$ENGINE_CARGO_DIR/xtask"|' "$wallet_build"
    fi
    grep -q 'MACOSX_DEPLOYMENT_TARGET="\$DEPLOYMENT_TARGET" CARGO="\$CARGO_BIN" CARGO_TARGET_DIR="\$ENGINE_CARGO_DIR/xtask"' "$wallet_build"
fi

config_swift="$root/packages/ApiCredentials/Sources/ApiCredentials/Config.swift"

if [ -n "${TELEGRAM_API_ID:-}" ] || [ -n "${TELEGRAM_API_HASH:-}" ]; then
    if [ -z "${TELEGRAM_API_ID:-}" ] || [ -z "${TELEGRAM_API_HASH:-}" ]; then
        echo "Both TELEGRAM_API_ID and TELEGRAM_API_HASH must be set together" >&2
        exit 1
    fi
    if [ -z "${ARTIFACT_PASSWORD:-}" ]; then
        echo "ARTIFACT_PASSWORD is required when injecting TELEGRAM_API_ID and TELEGRAM_API_HASH on a public repository" >&2
        exit 1
    fi
    if [[ ! "$TELEGRAM_API_ID" =~ ^[0-9]+$ ]] || [[ ! "$TELEGRAM_API_HASH" =~ ^[0-9A-Za-z]+$ ]]; then
        echo "Invalid TELEGRAM_API_ID or TELEGRAM_API_HASH format" >&2
        exit 1
    fi
    sed -i '' \
        -e '/public static var apiId/{' \
        -e 'n' \
        -e "s/return .*/return ${TELEGRAM_API_ID}/" \
        -e '}' \
        -e '/public static var apiHash/{' \
        -e 'n' \
        -e "s/return .*/return \"${TELEGRAM_API_HASH}\"/" \
        -e '}' \
        "$config_swift"
fi

if [ -n "${APPLE_TEAM_ID:-}" ]; then
    if [[ ! "$APPLE_TEAM_ID" =~ ^[A-Z0-9]{10}$ ]]; then
        echo "Invalid APPLE_TEAM_ID format" >&2
        exit 1
    fi
    for target in \
        "$root/Telegram-Mac/Telegram-Mac.entitlements" \
        "$root/Telegram-Mac/Telegram-Sandbox.entitlements" \
        "$root/TelegramShare/TelegramShare.entitlements" \
        "$config_swift" \
        "$root/tools/agent-harness/Packages/LocalAgent/Sources/LocalAgent/LocalAgentClient.swift"; do
        sed -i '' "s/6N38VWS5BX/${APPLE_TEAM_ID}/g" "$target"
    done
elif [ "${HAS_SIGNING_CERT:-false}" = "true" ]; then
    echo "APPLE_TEAM_ID is required when signing with a certificate" >&2
    exit 1
fi
