#!/bin/bash
# Keeps Xcode's compilation cache (a content-addressed store of compiler
# outputs) between CI builds, so a build that changes a few files replays
# every unchanged compile job instead of compiling the whole app again.
#
# DerivedData itself can't be reused on a fresh runner: a new checkout gives
# every file a new inode and modification time, so Xcode rebuilds everything.
# The compilation cache is keyed on file contents instead.
#
# The store's files are sparse, so actions/cache would read and write
# gigabytes of zeros. This script packs it with GNU tar --sparse and zstd
# into one archive that actions/cache restores and saves as is.
#
#   unpack  extracts the restored archive into the cache directory.
#   pack    archives the cache directory after the build and sets
#           save=true in GITHUB_OUTPUT when it is small enough to keep.
set -euo pipefail

cas_dir="${IGRAM_CAS_PATH:-$HOME/Library/Caches/IGramCompilationCache}"
archive="${IGRAM_CAS_ARCHIVE:-$HOME/igram-cas-archive/cas.tar.zst}"
# Uncompressed and compressed limits, in GB. A store past them is not saved;
# the next build starts from the last saved one instead.
max_gb="${IGRAM_CAS_MAX_GB:-16}"
max_archive_gb="${IGRAM_CAS_MAX_ARCHIVE_GB:-5}"

tar_bin="$(command -v gtar || command -v tar)"

size_kb() {
    du -sk "$1" 2>/dev/null | awk '{ print $1 }'
}

report() {
    if [ -d "$cas_dir" ]; then
        echo "Compilation cache at $cas_dir: $(du -sh "$cas_dir" | cut -f1) on disk, $(find "$cas_dir" -type f | wc -l | tr -d ' ') files"
    else
        echo "Compilation cache at $cas_dir: none"
    fi
}

output() {
    if [ -n "${GITHUB_OUTPUT:-}" ]; then
        echo "$1" >> "$GITHUB_OUTPUT"
    fi
}

case "${1:-}" in
    unpack)
        mkdir -p "$cas_dir"
        if [ -f "$archive" ]; then
            echo "Restored archive: $(du -sh "$archive" | cut -f1)"
            start=$SECONDS
            if zstd -dc -T0 "$archive" | "$tar_bin" -xSf - -C "$cas_dir"; then
                echo "Unpacked in $((SECONDS - start))s."
            else
                # A broken cache only costs a cold build; never fail on it.
                echo "::warning::Could not unpack the compilation cache; building without it."
                rm -rf "$cas_dir"
                mkdir -p "$cas_dir"
            fi
            rm -f "$archive"
        else
            echo "No restored compilation cache; this build fills a new one."
        fi
        report
        ;;
    pack)
        output "save=false"
        if [ ! -d "$cas_dir" ] || [ -z "$(ls -A "$cas_dir" 2>/dev/null)" ]; then
            echo "No compilation cache to save."
            exit 0
        fi
        report
        kb="$(size_kb "$cas_dir")"
        if [ "$kb" -gt $((max_gb * 1048576)) ]; then
            echo "::warning::Compilation cache is over ${max_gb} GB and is not saved; the next build reuses the last saved one."
            exit 0
        fi
        mkdir -p "$(dirname "$archive")"
        rm -f "$archive"
        start=$SECONDS
        if ! "$tar_bin" --sparse -cf - -C "$cas_dir" . | zstd -T0 -3 -q -o "$archive"; then
            echo "::warning::Could not pack the compilation cache; it is not saved."
            rm -f "$archive"
            exit 0
        fi
        archive_kb="$(size_kb "$archive")"
        echo "Packed $(du -sh "$archive" | cut -f1) in $((SECONDS - start))s."
        if [ "$archive_kb" -gt $((max_archive_gb * 1048576)) ]; then
            echo "::warning::Compilation cache archive is over ${max_archive_gb} GB and is not saved."
            rm -f "$archive"
            exit 0
        fi
        output "save=true"
        ;;
    *)
        echo "usage: compilation-cache.sh unpack|pack" >&2
        exit 2
        ;;
esac
