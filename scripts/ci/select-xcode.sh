#!/bin/bash
set -euo pipefail

selected="$(python3 - <<'PY'
from pathlib import Path
import plistlib

candidates = []
for app in Path("/Applications").glob("Xcode*.app"):
    if app.is_symlink() or not app.is_dir():
        continue
    plist = app / "Contents" / "Info.plist"
    if not plist.is_file():
        continue
    with plist.open("rb") as fh:
        info = plistlib.load(fh)
    version = str(info.get("CFBundleShortVersionString", "0"))
    parts = tuple(int(p) if p.isdigit() else 0 for p in version.split("."))
    is_beta = "beta" in app.name.lower()
    candidates.append((0 if is_beta else 1, parts, app.name, str(app)))

if candidates:
    candidates.sort()
    print(candidates[-1][3])
elif Path("/Applications/Xcode.app").exists():
    print(str(Path("/Applications/Xcode.app").resolve()))
PY
)"

if [ -z "$selected" ] || [ ! -d "$selected/Contents/Developer" ]; then
    echo "No usable Xcode installation found in /Applications" >&2
    exit 1
fi

sudo xcode-select -s "$selected/Contents/Developer"
if [ -L /Applications/Xcode.app ]; then
    sudo ln -sfn "$selected" /Applications/Xcode.app
fi
xcodebuild -version

xcode_version="$(xcodebuild -version | awk 'NR==1 { print $2 }')"
xcode_build="$(xcodebuild -version | awk 'NR==2 { print $3 }')"
xcode_major="${xcode_version%%.*}"

if [ "${1:-}" = "--with-metal" ]; then
    if [[ "$(xcodebuild -showComponent MetalToolchain 2>/dev/null || true)" != *"Status: installed"* ]]; then
        xcodebuild -downloadComponent MetalToolchain
    fi
fi

if [ -n "${GITHUB_ENV:-}" ]; then
    {
        echo "XCODE_APP=$selected"
        echo "XCODE_VERSION=$xcode_version"
        echo "XCODE_BUILD=$xcode_build"
        echo "XCODE_MAJOR=$xcode_major"
    } >> "$GITHUB_ENV"
fi
