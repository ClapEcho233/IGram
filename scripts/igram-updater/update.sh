#!/bin/bash
set -euo pipefail

export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
github_repo="${IGRAM_UPDATER_REPO:-ClapEcho233/IGram}"
app_path="${IGRAM_APP_PATH:-/Applications/Telegram.app}"
support_dir="${IGRAM_UPDATER_DIR:-$HOME/Library/Application Support/IGramUpdater}"
keychain_service="IGramUpdater"
keychain_account="artifact-password"
bundle_id="ru.keepcoder.Telegram"

state_file="$support_dir/installed-commit"
staged_app="$support_dir/staged/Telegram.app"
staged_commit_file="$support_dir/staged-commit"
prompted_file="$support_dir/prompted-commit"
previous_dir="$support_dir/previous"
work_dir="$support_dir/work"
lock_dir="$support_dir/lock"

force=false
check_only=false
for argument in "$@"; do
    case "$argument" in
        --force) force=true ;;
        --check) check_only=true ;;
        *) echo "usage: $0 [--force] [--check]" >&2; exit 2 ;;
    esac
done

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $*"
}

notify() {
    osascript -e "display notification \"$1\" with title \"IGram\"" >/dev/null 2>&1 || true
}

mkdir -p "$support_dir"
if ! mkdir "$lock_dir" 2>/dev/null; then
    if [ -n "$(find "$lock_dir" -maxdepth 0 -mmin +120 2>/dev/null)" ]; then
        rm -rf "$lock_dir"
        mkdir "$lock_dir"
    else
        log "another update is running"
        exit 0
    fi
fi
trap 'rm -rf "$lock_dir" "$work_dir"' EXIT

installed_commit() {
    if [ -f "$app_path/Contents/Info.plist" ]; then
        local stamped
        stamped="$(plutil -extract IGramCommit raw "$app_path/Contents/Info.plist" 2>/dev/null || true)"
        if [ -n "$stamped" ]; then
            echo "$stamped"
            return
        fi
    fi
    cat "$state_file" 2>/dev/null || true
}

app_is_running() {
    pgrep -f "^$app_path/Contents/MacOS/" >/dev/null 2>&1
}

latest_build() {
    local runs run_id head_sha artifact
    runs="$(gh api "repos/$github_repo/actions/workflows/build.yml/runs?branch=master&status=success&per_page=10" \
        --jq ".workflow_runs[] | select(.head_repository.full_name == \"$github_repo\") | \"\(.id) \(.head_sha)\"")"
    while read -r run_id head_sha; do
        [ -n "$run_id" ] || continue
        artifact="$(gh api "repos/$github_repo/actions/runs/$run_id/artifacts" \
            --jq '[.artifacts[] | select(.expired == false) | select(.name | test("^IGram-[0-9a-f]+-Release$"))][0].name // empty')"
        if [ -n "$artifact" ]; then
            echo "$run_id $head_sha $artifact"
            return
        fi
    done <<< "$runs"
}

prepare() {
    local run_id="$1" commit="$2" artifact="$3"
    rm -rf "$work_dir"
    mkdir -p "$work_dir/download" "$work_dir/unpacked" "$work_dir/app"
    log "downloading $artifact from run $run_id"
    gh run download "$run_id" --repo "$github_repo" --name "$artifact" --dir "$work_dir/download"
    local archive zip
    archive="$(find "$work_dir/download" -maxdepth 1 \( -name '*.7z' -o -name '*.zip' \) | head -1)"
    if [ -z "$archive" ]; then
        log "artifact has no archive"
        return 1
    fi
    if [[ "$archive" == *.7z ]]; then
        if ! security find-generic-password -s "$keychain_service" -a "$keychain_account" -w 2>/dev/null \
            | 7z x -y -o"$work_dir/unpacked" "$archive" >/dev/null; then
            log "could not decrypt the artifact; run install.sh again to store the artifact password"
            notify "Update failed: wrong or missing artifact password"
            return 1
        fi
        zip="$(find "$work_dir/unpacked" -maxdepth 1 -name '*.zip' | head -1)"
    else
        zip="$archive"
    fi
    ditto -x -k "$zip" "$work_dir/app"
    local new_app="$work_dir/app/Telegram.app"
    if [ "$(plutil -extract CFBundleIdentifier raw "$new_app/Contents/Info.plist" 2>/dev/null)" != "$bundle_id" ]; then
        log "unexpected app bundle in the artifact"
        return 1
    fi
    plutil -replace IGramCommit -string "$commit" "$new_app/Contents/Info.plist"
    bash "$repo_root/scripts/ci/sign-local.sh" "$new_app"
    rm -rf "$(dirname "$staged_app")"
    mkdir -p "$(dirname "$staged_app")"
    mv "$new_app" "$staged_app"
    echo "$commit" > "$staged_commit_file"
    log "staged ${commit:0:8}"
}

install_staged() {
    local commit
    commit="$(cat "$staged_commit_file")"
    rm -rf "$previous_dir"
    mkdir -p "$previous_dir"
    if [ -d "$app_path" ]; then
        mv "$app_path" "$previous_dir/Telegram.app"
    fi
    if ! mv "$staged_app" "$app_path"; then
        if [ -d "$previous_dir/Telegram.app" ]; then
            mv "$previous_dir/Telegram.app" "$app_path"
        fi
        log "could not move the new app into place"
        return 1
    fi
    echo "$commit" > "$state_file"
    rm -f "$staged_commit_file" "$prompted_file"
    rm -rf "$(dirname "$staged_app")"
    log "installed ${commit:0:8}"
}

ask_restart() {
    local commit="$1" answer
    if [ "$(cat "$prompted_file" 2>/dev/null)" = "$commit" ]; then
        return 1
    fi
    echo "$commit" > "$prompted_file"
    answer="$(osascript -e "display dialog \"IGram 有新版本（${commit:0:8}）。现在重启 IGram 安装吗？选择“稍后”会在你退出 IGram 后自动安装。\" with title \"IGram 更新\" buttons {\"稍后\", \"立即重启\"} default button \"立即重启\" giving up after 600" -e 'button returned of result' 2>/dev/null || true)"
    [ "$answer" = "立即重启" ]
}

quit_app() {
    osascript -l JavaScript -e "ObjC.import('AppKit'); const apps = \$.NSRunningApplication.runningApplicationsWithBundleIdentifier('$bundle_id'); for (let i = 0; i < apps.count; i++) { apps.objectAtIndex(i).terminate; }" >/dev/null 2>&1 || true
    local waited=0
    while app_is_running; do
        if [ "$waited" -ge 60 ]; then
            return 1
        fi
        sleep 1
        waited=$((waited + 1))
    done
}

current="$(installed_commit)"
build="$(latest_build)"
if [ -z "$build" ]; then
    log "no successful build with a Release artifact"
    exit 0
fi
read -r run_id latest artifact <<< "$build"

if $check_only; then
    echo "installed: ${current:-unknown}"
    echo "latest:    $latest (run $run_id, $artifact)"
    exit 0
fi

if [ "$current" = "$latest" ] && ! $force; then
    rm -rf "$(dirname "$staged_app")" "$staged_commit_file" "$prompted_file"
    exit 0
fi

if [ "$(cat "$staged_commit_file" 2>/dev/null)" != "$latest" ] || [ ! -d "$staged_app" ]; then
    prepare "$run_id" "$latest" "$artifact"
fi

if app_is_running; then
    if ask_restart "$latest"; then
        if quit_app; then
            install_staged
            open "$app_path"
            notify "Updated to ${latest:0:8}"
        else
            log "IGram did not quit; the update stays staged"
        fi
    else
        log "IGram is running; ${latest:0:8} installs after it quits"
    fi
else
    install_staged
    notify "Updated to ${latest:0:8}"
fi
