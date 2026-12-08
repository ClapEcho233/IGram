#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

configuration="${CONFIGURATION:-Release}"
destination="platform=macOS,arch=arm64"
only_active_arch=YES
if [ "$(uname -m)" != "arm64" ]; then
    destination="generic/platform=macOS"
    only_active_arch=NO
fi
args=(
    -workspace "$root/Telegram-Mac.xcworkspace"
    -scheme Telegram
    -configuration "$configuration"
    -destination "$destination"
    -derivedDataPath "$root/build/DD"
    -skipPackagePluginValidation
    -skipMacroValidation
    -disableAutomaticPackageResolution
    ARCHS=arm64
    "ONLY_ACTIVE_ARCH=$only_active_arch"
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

xcodebuild "${args[@]}" build

app_path="$root/build/DD/Build/Products/$configuration/Telegram.app"
if [ ! -d "$app_path" ]; then
    echo "Expected app bundle not found at $app_path" >&2
    exit 1
fi
