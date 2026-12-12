#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

digest="$({
    echo "schema=2"
    echo "os=$(uname -s)"
    echo "arch=$(uname -m)"
    echo "xcode=${XCODE_VERSION:-unknown}:${XCODE_BUILD:-unknown}"
    echo "cargo=$(cargo --version 2>/dev/null || echo missing)"
    for repo in \
        submodules/telegram-ios \
        submodules/telegram-ios/third-party/td/td \
        submodules/telegram-ios/third-party/dav1d/dav1d \
        submodules/telegram-ios/third-party/mtproto-engine \
        submodules/telegram-ios/third-party/wallet-engine/wallet-engine \
        submodules/tg_owt \
        submodules/nova \
        submodules/tlottie \
        submodules/tinyasr \
        third-party/twidget \
        third-party/widget-sandbox; do
        echo "repo:$repo=$(git -C "$repo" rev-parse HEAD 2>/dev/null || echo missing)"
    done
    while IFS= read -r file; do
        [ -f "$file" ] || continue
        shasum -a 256 "$file"
    done < <(
        {
            printf '%s\n' \
                scripts/configure_frameworks.sh \
                scripts/framework-inputs.sh \
                scripts/prepare-telegram-ios.sh \
                scripts/telegram-ios-macos.patch \
                scripts/prepare-telegram-api.py \
                scripts/prepare-flat-serialization.py \
                scripts/prepare-lean-sync-core.py
            find core-xprojects -maxdepth 3 \( -name 'project.pbxproj' -o -name 'build.sh' -o -name 'apply-ffi-availability.py' -o -name 'ffi-availability.txt' \)
        } | LC_ALL=C sort -u
    )
} | shasum -a 256 | cut -c1-16)"

prefix="frameworks-v2-$(uname -m)-xcode${XCODE_MAJOR:-0}-"
key="${prefix}${digest}"

if [ -n "${GITHUB_OUTPUT:-}" ]; then
    {
        echo "key=$key"
        echo "restore_key=$prefix"
    } >> "$GITHUB_OUTPUT"
else
    echo "$key"
fi
