#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

configuration="${CONFIGURATION:-Release}"
args=(
    -workspace "$root/Telegram-Mac.xcworkspace"
    -scheme Telegram
    -configuration "$configuration"
    -destination "platform=macOS,arch=arm64"
    -derivedDataPath "$root/build/DD"
    -skipPackagePluginValidation
    -skipMacroValidation
    -disableAutomaticPackageResolution
    ARCHS=arm64
    ONLY_ACTIVE_ARCH=YES
    # The cloud build ships no dSYMs, and dsymutil on the app's large
    # binaries costs minutes and memory at the end of every build.
    DEBUG_INFORMATION_FORMAT=dwarf
    'SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) GITHUB'
)

if [ "${XCODE_MAJOR:-0}" -ge 27 ]; then
    args+=(MACOSX_DEPLOYMENT_TARGET=12.0)
fi

# Xcode's compilation cache replays compile jobs whose inputs haven't changed
# since an earlier build; scripts/ci/compilation-cache.sh carries the store
# between runs. Set the repository variable IGRAM_COMPILATION_CACHE to NO to
# build without it.
compilation_cache="${IGRAM_COMPILATION_CACHE:-YES}"
cas_dir="${IGRAM_CAS_PATH:-$HOME/Library/Caches/IGramCompilationCache}"
# The 3-CPU, 7 GB runner already drops to about a third of its memory free
# with three whole-module Swift compiles at once. With the compilation cache
# on, the first build also stores every output and lost its runner, so it
# runs two compile tasks at a time (IGRAM_BUILD_JOBS overrides this).
build_jobs="${IGRAM_BUILD_JOBS:-}"
if [ "$compilation_cache" = "YES" ]; then
    build_jobs="${build_jobs:-2}"
    mkdir -p "$cas_dir"
    args+=(
        COMPILATION_CACHE_ENABLE_CACHING=YES
        COMPILATION_CACHE_ENABLE_DIAGNOSTIC_REMARKS=YES
        "COMPILATION_CACHE_CAS_PATH=$cas_dir"
    )
else
    args+=(COMPILATION_CACHE_ENABLE_CACHING=NO)
fi
if [ -n "$build_jobs" ]; then
    args+=(-jobs "$build_jobs")
fi
echo "Compilation cache: $compilation_cache ($cas_dir), jobs: ${build_jobs:-default}"

if [ "${HAS_SIGNING_CERT:-false}" = "true" ]; then
    args+=(
        CODE_SIGN_STYLE=Manual
        "DEVELOPMENT_TEAM=$APPLE_TEAM_ID"
        "CODE_SIGN_IDENTITY=Apple Development"
        "PROVISIONING_PROFILE_SPECIFIER="
    )
else
    args+=(CODE_SIGNING_ALLOWED=NO)
fi

bash "$root/scripts/ci/runner-health.sh"
bash "$root/scripts/ci/runner-health.sh" watch 300 &
health_pid=$!
trap 'kill "$health_pid" 2>/dev/null || true' EXIT

# SwiftPM keys its manifest cache on the environment. GitHub sets variables
# that change on every run (GITHUB_RUN_ID, RUNNER_TRACKING_ID, the step
# file paths, ...), so the cache never matched and every build compiled all
# ~270 Package.swift files again (about 25 minutes). No manifest or build
# phase reads these, so run xcodebuild without them.
#
# Any new variable has the same effect: IGRAM_COMPILATION_CACHE alone made
# every manifest miss, and the 25-minute recompile pushed the 7 GB runner
# 3 GB into swap until GitHub cancelled the job (runs 49308902484 and
# 49559526343). IGRAM_* settings are read by these scripts, not by Xcode,
# so they stay out too. Keep new workflow variables under that prefix.
volatile=()
while IFS= read -r name; do
    case "$name" in
        GITHUB_*|RUNNER_*|ACTIONS_*|INVOCATION_ID|JOURNAL_STREAM|IGRAM_*) volatile+=(-u "$name") ;;
    esac
done < <(compgen -e)

manifests="$HOME/Library/Caches/org.swift.swiftpm/manifests"
echo "SwiftPM manifest cache before the build: $(du -sh "$manifests" 2>/dev/null | cut -f1 || echo none)"
echo "Environment passed to xcodebuild (name and value digest, to compare between runs):"
env ${volatile[@]+"${volatile[@]}"} /bin/bash -c 'for name in $(compgen -e | LC_ALL=C sort); do [ "$name" = _ ] && continue; printf "  %s %s\n" "$name" "$(printf "%s" "${!name}" | shasum -a 256 | cut -c1-8)"; done'

log="$root/build/xcodebuild.log"
mkdir -p "$(dirname "$log")"
guard_flag="$root/build/memory-guard-stopped"
rm -f "$guard_flag"
bash "$root/scripts/ci/memory-guard.sh" "$guard_flag" &
guard_pid=$!
trap 'kill "$health_pid" "$guard_pid" 2>/dev/null || true' EXIT
start=$SECONDS
status=0
env ${volatile[@]+"${volatile[@]}"} xcodebuild "${args[@]}" build 2>&1 | tee "$log" || status=$?
kill "$guard_pid" 2>/dev/null || true
echo "xcodebuild took $(( (SECONDS - start) / 60 )) min."
echo "SwiftPM manifest cache after the build: $(du -sh "$manifests" 2>/dev/null | cut -f1 || echo none)"

# Count the compiler's cache remarks so each run shows how much it reused.
# Swift prints one "replay output file" remark per output of a replayed job.
if [ "$compilation_cache" = "YES" ]; then
    hits="$(grep -ciE 'compile job cache hit|replay output file' "$log" || true)"
    misses="$(grep -ciE 'cache miss' "$log" || true)"
    summary="Compilation cache remarks: $hits hits, $misses misses; xcodebuild took $(( (SECONDS - start) / 60 )) min"
    echo "$summary"
    echo "$summary" > "$root/build/compilation-cache.txt"
fi

if [ -f "$guard_flag" ]; then
    echo "Build stopped by the memory guard: $(cat "$guard_flag")" >&2
    echo "Stopped by the memory guard: $(cat "$guard_flag")" >> "$root/build/compilation-cache.txt"
    exit 1
fi
if [ "$status" -ne 0 ]; then
    exit "$status"
fi

app_path="$root/build/DD/Build/Products/$configuration/Telegram.app"
if [ ! -d "$app_path" ]; then
    echo "Expected app bundle not found at $app_path" >&2
    exit 1
fi
