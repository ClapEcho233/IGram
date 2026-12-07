#!/bin/bash
set -euo pipefail

missing=()
for pkg in cmake ninja meson nasm yasm autoconf automake libtool; do
    if ! brew list --formula "$pkg" >/dev/null 2>&1; then
        missing+=("$pkg")
    fi
done

if ! command -v 7z >/dev/null 2>&1 && ! brew list --formula p7zip >/dev/null 2>&1; then
    missing+=(p7zip)
fi

if [ "${#missing[@]}" -gt 0 ]; then
    HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 brew install "${missing[@]}"
fi

if [ -x "$HOME/.cargo/bin/rustup" ]; then
    export PATH="$HOME/.cargo/bin:$PATH"
elif [ -x "/opt/homebrew/opt/rustup/bin/rustup" ]; then
    export PATH="/opt/homebrew/opt/rustup/bin:$PATH"
fi

if ! command -v rustup >/dev/null 2>&1; then
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path --profile minimal
    export PATH="$HOME/.cargo/bin:$PATH"
fi

rustup_dir="$(dirname "$(command -v rustup)")"
if [ -n "${GITHUB_PATH:-}" ] && [ -d "$rustup_dir" ]; then
    echo "$rustup_dir" >> "$GITHUB_PATH"
fi

rustup target add aarch64-apple-darwin x86_64-apple-darwin

if [ "$(uname -m)" = "arm64" ]; then
    if ! arch -x86_64 /usr/bin/true >/dev/null 2>&1; then
        sudo softwareupdate --install-rosetta --agree-to-license
    fi
fi
