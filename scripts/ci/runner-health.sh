#!/bin/bash
set -uo pipefail

snapshot() {
    echo "== runner health $(date -u +%H:%M:%S) cpu=$(sysctl -n hw.ncpu) memory=$(( $(sysctl -n hw.memsize) / 1073741824 ))GB"
    df -h "$HOME" | awk 'NR == 2 { print "disk: " $4 " free of " $2 }'
    memory_pressure -Q 2>/dev/null | tail -1
    echo "swap: $(sysctl -n vm.swapusage 2>/dev/null)"
    ps -axo rss=,pcpu=,etime=,ucomm= | sort -rn | head -8 | awk '{ printf "  %6d MB %6s%% %12s %s\n", $1 / 1024, $2, $3, $4 }'
}

case "${1:-snapshot}" in
    watch)
        interval="${2:-300}"
        while true; do
            sleep "$interval"
            snapshot
        done
        ;;
    *)
        snapshot
        ;;
esac
