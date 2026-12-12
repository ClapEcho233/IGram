#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

mode="${1:-all}"
telegram_ios_ref="${TELEGRAM_IOS_REF:-4334a025cfdfcbf10ed5d98d5f07914797e7c19f}"
loom_ref="${LOOM_REF:-}"
loom_fallback_ref="b4dfc82248e316d1c81fcc5b0c6c8c7fcde54471"

git config --global url."https://github.com/".insteadOf "git@github.com:"
git config --global url."https://gitlab.com/".insteadOf "git@gitlab.com:"

update_loom() {
    git submodule update --init -- packages/Loom
    local pinned_loom
    pinned_loom="$(git -C packages/Loom rev-parse HEAD)"
    if [ -n "$loom_ref" ]; then
        git -C packages/Loom fetch origin "$loom_ref" || git -C packages/Loom fetch origin
        git -C packages/Loom checkout "$loom_ref"
    else
        git -C packages/Loom fetch origin "$loom_fallback_ref" || git -C packages/Loom fetch origin
        if git -C packages/Loom merge-base --is-ancestor "$pinned_loom" "$loom_fallback_ref"; then
            git -C packages/Loom checkout "$loom_fallback_ref"
        fi
    fi
    echo "Loom HEAD: $(git -C packages/Loom rev-parse HEAD)"
}

if [ "$mode" = "--loom-only" ]; then
    update_loom
    exit 0
fi

paths=()
while IFS= read -r path; do
    case "$path" in
        submodules/telegram-ios|tools/agent-harness|packages/Loom|"")
            continue
            ;;
        *)
            paths+=("$path")
            ;;
    esac
done < <(git config --file .gitmodules --get-regexp '^submodule\..*\.path$' | awk '{ print $2 }')

if [ "${#paths[@]}" -gt 0 ]; then
    git submodule update --init --recursive -- "${paths[@]}"
fi

# Upstream builds LocalAgent from tools/agent-harness; its own nested submodules aren't needed.
git submodule update --init -- tools/agent-harness

update_loom

rm -rf submodules/telegram-ios
git clone --filter=blob:none --no-checkout https://github.com/TelegramMessenger/Telegram-iOS.git submodules/telegram-ios
if ! git -C submodules/telegram-ios checkout "$telegram_ios_ref"; then
    git -C submodules/telegram-ios fetch origin "$telegram_ios_ref"
    git -C submodules/telegram-ios checkout FETCH_HEAD
fi
git -C submodules/telegram-ios submodule update --init -- \
    third-party/td/td \
    third-party/dav1d/dav1d \
    third-party/mtproto-engine \
    third-party/wallet-engine/wallet-engine

echo "Telegram-iOS HEAD: $(git -C submodules/telegram-ios rev-parse HEAD)"
