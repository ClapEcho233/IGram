#!/bin/bash
set -euo pipefail

temp_dir="${RUNNER_TEMP:-/tmp}"
keychain_path="$temp_dir/build-igram.keychain-db"
cert_path="$temp_dir/build-igram.p12"

rm -f "$cert_path"
if [ -f "$keychain_path" ]; then
    security delete-keychain "$keychain_path" >/dev/null 2>&1 || rm -f "$keychain_path"
fi
