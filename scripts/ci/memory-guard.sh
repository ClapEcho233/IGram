#!/bin/bash
# Watches memory while xcodebuild runs and stops the build before the runner
# runs out of memory. A runner that runs out stops answering GitHub, which
# then marks the job lost and keeps no log (run 49308902484). A build this
# script stops fails normally instead: its log, runner health diagnostics and
# the compilation cache it filled so far are all kept.
#
#   memory-guard.sh <flag-file>
#
# Stops xcodebuild after IGRAM_MEMORY_GUARD_CHECKS checks in a row (15 s
# apart) with system-wide free memory at or under IGRAM_MEMORY_GUARD_FREE
# percent, or as many checks in a row with swap use over
# IGRAM_MEMORY_GUARD_SWAP_MB. macOS kept reporting about 30% free while it
# swapped 3 GB, so swap is the signal that matters; a normal build stays
# under 0.5 GB.
set -uo pipefail

flag="${1:?usage: memory-guard.sh <flag-file>}"
min_free="${IGRAM_MEMORY_GUARD_FREE:-8}"
needed="${IGRAM_MEMORY_GUARD_CHECKS:-4}"
max_swap_mb="${IGRAM_MEMORY_GUARD_SWAP_MB:-2560}"

low=0
swapping=0
while true; do
    sleep 15
    free="$(memory_pressure -Q 2>/dev/null | awk -F': ' '/free percentage/ { gsub("%", "", $2); print $2 }')"
    swap_mb="$(sysctl -n vm.swapusage 2>/dev/null | awk '{ for (i = 1; i <= NF; i++) if ($i == "used") { v = $(i + 2); sub("M", "", v); print int(v) } }')"
    free="${free:-100}"
    swap_mb="${swap_mb:-0}"
    if [ "$free" -le "$min_free" ]; then
        low=$((low + 1))
    else
        low=0
    fi
    if [ "$swap_mb" -gt "$max_swap_mb" ]; then
        swapping=$((swapping + 1))
    else
        swapping=0
    fi
    reason=""
    if [ "$low" -ge "$needed" ]; then
        reason="free memory at ${free}% for $((needed * 15)) s"
    elif [ "$swapping" -ge "$needed" ]; then
        reason="swap use over ${max_swap_mb} MB for $((needed * 15)) s (now ${swap_mb} MB)"
    fi
    if [ -n "$reason" ]; then
        echo "::error::Memory guard stopped xcodebuild: $reason. The runner would otherwise stop responding."
        echo "$reason" > "$flag"
        bash "$(dirname "$0")/runner-health.sh"
        pkill -INT -x xcodebuild 2>/dev/null || true
        sleep 30
        pkill -KILL -x xcodebuild 2>/dev/null || true
        pkill -KILL -x swift-frontend 2>/dev/null || true
        pkill -KILL -x clang 2>/dev/null || true
        exit 0
    fi
done
