#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
repo="$root/submodules/telegram-ios"
patch="$root/patches/telegram-ios/igram-core-hooks.patch"
files=(
  submodules/TelegramCore/Sources/IGram/IGramCoreHooks.swift
  submodules/TelegramCore/Sources/State/Sync/StateReplay+Messages.swift
  submodules/TelegramCore/Sources/State/ManagedLocalInputActivities.swift
  submodules/TelegramCore/Sources/PendingMessages/EnqueueMessage.swift
)

is_applied() {
  git -C "$repo" apply --reverse --check "$patch" >/dev/null 2>&1
}

case "${1:-apply}" in
  apply)
    if is_applied; then
      echo "IGram TelegramCore hooks already applied"
    else
      git -C "$repo" apply "$patch"
      echo "IGram TelegramCore hooks applied"
    fi
    ;;
  revert)
    if is_applied; then
      git -C "$repo" apply --reverse "$patch"
      echo "IGram TelegramCore hooks reverted"
    else
      echo "IGram TelegramCore hooks are not applied"
    fi
    ;;
  check)
    if is_applied; then
      echo "applied"
    elif git -C "$repo" apply --check "$patch" >/dev/null 2>&1; then
      echo "applies cleanly"
    else
      echo "does not apply: TelegramCore changed under the hooks, refresh the patch" >&2
      exit 1
    fi
    ;;
  refresh)
    git -C "$repo" add -N -- "${files[0]}"
    git -C "$repo" diff -- "${files[@]}" > "$patch"
    git -C "$repo" reset -q -- "${files[0]}"
    echo "wrote $patch"
    ;;
  *)
    echo "usage: $0 [apply|revert|check|refresh]" >&2
    exit 2
    ;;
esac
