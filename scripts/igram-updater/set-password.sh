#!/bin/bash
set -euo pipefail

github_repo="${IGRAM_UPDATER_REPO:-ClapEcho233/IGram}"

echo "Enter the ARTIFACT_PASSWORD secret of $github_repo (stored in your login Keychain):"
security add-generic-password -U -s IGramUpdater -a artifact-password -l "IGram artifact password" -w
echo "Saved. IGram uses it to unpack updates."
