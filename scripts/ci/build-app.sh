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
    'SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) GITHUB'
)

if [ "${XCODE_MAJOR:-0}" -ge 27 ]; then
    args+=(MACOSX_DEPLOYMENT_TARGET=12.0)
fi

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
volatile=()
while IFS= read -r name; do
    case "$name" in
        GITHUB_*|RUNNER_*|ACTIONS_*|INVOCATION_ID|JOURNAL_STREAM) volatile+=(-u "$name") ;;
    esac
done < <(compgen -e)

manifests="$HOME/Library/Caches/org.swift.swiftpm/manifests"
echo "SwiftPM manifest cache before the build: $(du -sh "$manifests" 2>/dev/null | cut -f1 || echo none)"
echo "Environment passed to xcodebuild (name and value digest, to compare between runs):"
env ${volatile[@]+"${volatile[@]}"} /bin/bash -c 'for name in $(compgen -e | LC_ALL=C sort); do [ "$name" = _ ] && continue; printf "  %s %s\n" "$name" "$(printf "%s" "${!name}" | shasum -a 256 | cut -c1-8)"; done'

env ${volatile[@]+"${volatile[@]}"} xcodebuild "${args[@]}" build
echo "SwiftPM manifest cache after the build: $(du -sh "$manifests" 2>/dev/null | cut -f1 || echo none)"

app_path="$root/build/DD/Build/Products/$configuration/Telegram.app"
if [ ! -d "$app_path" ]; then
    echo "Expected app bundle not found at $app_path" >&2
    exit 1
fi
