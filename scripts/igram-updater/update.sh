#!/bin/bash
set -euo pipefail

export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

script_dir="$(cd "$(dirname "$0")" && pwd)"
cache_dir="${IGRAM_UPDATER_DIR:-$HOME/Library/Caches/IGramUpdater}"
log_file="${IGRAM_UPDATER_LOG:-$HOME/Library/Logs/IGramUpdater.log}"
keychain_service="IGramUpdater"
keychain_account="artifact-password"
bundle_id="ru.keepcoder.Telegram"
app_name="IGram.app"

staged_app="$cache_dir/staged/$app_name"
staged_commit_file="$cache_dir/staged-commit"
previous_dir="$cache_dir/previous"
work_dir="$cache_dir/work"
lock_dir="$cache_dir/lock"

if [ -f "$script_dir/sign-local.sh" ]; then
    sign_script="$script_dir/sign-local.sh"
    export IGRAM_ENTITLEMENTS_DIR="$script_dir/entitlements"
else
    sign_script="$script_dir/../ci/sign-local.sh"
fi

mkdir -p "$cache_dir" "$(dirname "$log_file")"
if [ ! -t 1 ]; then
    exec >>"$log_file" 2>&1
fi

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $*"
}

notify() {
    osascript -e "display notification \"$1\" with title \"IGram\"" >/dev/null 2>&1 || true
}

fail_alert() {
    osascript -e "display alert \"IGram 更新失败\" message \"$1\n\n详情见 ~/Library/Logs/IGramUpdater.log\" as critical" >/dev/null 2>&1 || true
}

usage() {
    echo "usage: $0 [--app PATH] [--force] [--check]" >&2
    echo "       $0 prepare --repo OWNER/NAME --run ID --commit SHA --artifact NAME" >&2
    echo "       $0 install --app PATH [--pid PID] [--relaunch]" >&2
    exit 2
}

acquire_lock() {
    if ! mkdir "$lock_dir" 2>/dev/null; then
        if [ -n "$(find "$lock_dir" -maxdepth 0 -mmin +120 2>/dev/null)" ]; then
            rm -rf "$lock_dir"
            mkdir "$lock_dir"
        else
            log "another update is running"
            exit 1
        fi
    fi
    trap 'rm -rf "$lock_dir" "$work_dir"' EXIT
}

app_running() {
    pgrep -f "^$1/Contents/MacOS/" >/dev/null 2>&1
}

terminate_app() {
    osascript -l JavaScript -e "ObjC.import('AppKit'); const apps = \$.NSRunningApplication.runningApplicationsWithBundleIdentifier('$bundle_id'); for (let i = 0; i < apps.count; i++) { apps.objectAtIndex(i).terminate; }" >/dev/null 2>&1 || true
}

wait_for_exit() {
    local pid="$1" app="$2" limit="$3" waited=0
    while { [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; } || { [ -z "$pid" ] && app_running "$app"; }; do
        if [ "$waited" -ge "$limit" ]; then
            return 1
        fi
        sleep 1
        waited=$((waited + 1))
    done
}

latest_build() {
    local repo="$1" runs run_id head_sha artifact
    runs="$(gh api "repos/$repo/actions/workflows/build.yml/runs?branch=master&status=success&per_page=10" \
        --jq ".workflow_runs[] | select(.head_repository.full_name == \"$repo\") | \"\(.id) \(.head_sha)\"")"
    while read -r run_id head_sha; do
        [ -n "$run_id" ] || continue
        artifact="$(gh api "repos/$repo/actions/runs/$run_id/artifacts" \
            --jq '[.artifacts[] | select(.expired == false) | select(.name | test("^IGram-[0-9a-f]+-Release$"))][0].name // empty')"
        if [ -n "$artifact" ]; then
            echo "$run_id $head_sha $artifact"
            return
        fi
    done <<< "$runs"
}

installed_commit() {
    plutil -extract IGramCommit raw "$1/Contents/Info.plist" 2>/dev/null || true
}

prepare() {
    local repo="$1" run_id="$2" commit="$3" artifact="$4"
    if [ "$(cat "$staged_commit_file" 2>/dev/null)" = "$commit" ] && [ -d "$staged_app" ]; then
        log "reusing staged ${commit:0:8}"
        return 0
    fi
    rm -rf "$work_dir"
    mkdir -p "$work_dir/download" "$work_dir/unpacked" "$work_dir/app"
    log "downloading $artifact from run $run_id"
    if ! gh run download "$run_id" --repo "$repo" --name "$artifact" --dir "$work_dir/download"; then
        log "download failed"
        return 1
    fi
    local archive zip new_app
    archive="$(find "$work_dir/download" -maxdepth 1 \( -name '*.7z' -o -name '*.zip' \) | head -1)"
    if [ -z "$archive" ]; then
        log "artifact has no archive"
        return 1
    fi
    if [[ "$archive" == *.7z ]]; then
        if ! security find-generic-password -s "$keychain_service" -a "$keychain_account" -w 2>/dev/null \
            | 7z x -y -o"$work_dir/unpacked" "$archive" >/dev/null; then
            log "could not decrypt the artifact; store the password with scripts/igram-updater/set-password.sh"
            return 1
        fi
        zip="$(find "$work_dir/unpacked" -maxdepth 1 -name '*.zip' | head -1)"
    else
        zip="$archive"
    fi
    ditto -x -k "$zip" "$work_dir/app"
    new_app="$(find "$work_dir/app" -maxdepth 1 -name '*.app' | head -1)"
    if [ -z "$new_app" ] || [ "$(plutil -extract CFBundleIdentifier raw "$new_app/Contents/Info.plist" 2>/dev/null)" != "$bundle_id" ]; then
        log "unexpected app bundle in the artifact"
        return 1
    fi
    plutil -replace IGramCommit -string "$commit" "$new_app/Contents/Info.plist"
    plutil -replace CFBundleName -string IGram "$new_app/Contents/Info.plist"
    plutil -replace CFBundleDisplayName -string IGram "$new_app/Contents/Info.plist"
    if ! bash "$sign_script" "$new_app"; then
        log "signing failed"
        return 1
    fi
    rm -rf "$(dirname "$staged_app")"
    mkdir -p "$(dirname "$staged_app")"
    mv "$new_app" "$staged_app"
    echo "$commit" > "$staged_commit_file"
    log "staged ${commit:0:8}"
}

install_staged() {
    local app="$1" target commit
    if [ ! -d "$staged_app" ]; then
        log "nothing staged"
        return 1
    fi
    commit="$(cat "$staged_commit_file" 2>/dev/null || true)"
    target="$(dirname "$app")/$app_name"
    rm -rf "$previous_dir"
    mkdir -p "$previous_dir"
    if [ -d "$app" ]; then
        mv "$app" "$previous_dir/"
    fi
    if [ "$target" != "$app" ] && [ -d "$target" ]; then
        mv "$target" "$previous_dir/previous-$app_name"
    fi
    if ! mv "$staged_app" "$target"; then
        if [ -d "$previous_dir/$(basename "$app")" ]; then
            mv "$previous_dir/$(basename "$app")" "$app"
        fi
        log "could not move the new app into place"
        return 1
    fi
    rm -rf "$(dirname "$staged_app")" "$staged_commit_file"
    log "installed ${commit:0:8} at $target"
    installed_target="$target"
}

command="${1:-}"
case "$command" in
    prepare)
        shift
        repo="" run_id="" commit="" artifact=""
        while [ $# -gt 0 ]; do
            case "$1" in
                --repo) repo="$2"; shift 2 ;;
                --run) run_id="$2"; shift 2 ;;
                --commit) commit="$2"; shift 2 ;;
                --artifact) artifact="$2"; shift 2 ;;
                *) usage ;;
            esac
        done
        [ -n "$repo" ] && [ -n "$run_id" ] && [ -n "$commit" ] && [ -n "$artifact" ] || usage
        acquire_lock
        prepare "$repo" "$run_id" "$commit" "$artifact"
        ;;
    install)
        shift
        app="" pid="" relaunch=false
        while [ $# -gt 0 ]; do
            case "$1" in
                --app) app="$2"; shift 2 ;;
                --pid) pid="$2"; shift 2 ;;
                --relaunch) relaunch=true; shift ;;
                *) usage ;;
            esac
        done
        [ -n "$app" ] || usage
        acquire_lock
        if ! wait_for_exit "$pid" "$app" 600; then
            log "IGram did not quit; the update stays staged"
            exit 1
        fi
        installed_target=""
        if ! install_staged "$app"; then
            fail_alert "无法替换 IGram。"
            if $relaunch && [ -d "$app" ]; then
                open "$app"
            fi
            exit 1
        fi
        if $relaunch; then
            open "$installed_target"
        fi
        ;;
    *)
        app="${IGRAM_APP_PATH:-}" force=false check_only=false
        repo="${IGRAM_UPDATER_REPO:-ClapEcho233/IGram}"
        while [ $# -gt 0 ]; do
            case "$1" in
                --app) app="$2"; shift 2 ;;
                --force) force=true; shift ;;
                --check) check_only=true; shift ;;
                *) usage ;;
            esac
        done
        if [ -z "$app" ]; then
            for candidate in "/Applications/$app_name" /Applications/Telegram.app; do
                if [ -d "$candidate" ] && [ "$(plutil -extract CFBundleIdentifier raw "$candidate/Contents/Info.plist" 2>/dev/null)" = "$bundle_id" ]; then
                    app="$candidate"
                    break
                fi
            done
        fi
        [ -n "$app" ] || { echo "No installed IGram found; pass --app PATH" >&2; exit 1; }
        build="$(latest_build "$repo")"
        [ -n "$build" ] || { log "no successful build with a Release artifact"; exit 1; }
        read -r run_id latest artifact <<< "$build"
        current="$(installed_commit "$app")"
        if $check_only; then
            echo "app:       $app"
            echo "installed: ${current:-unknown}"
            echo "latest:    $latest (run $run_id, $artifact)"
            exit 0
        fi
        if [ "$current" = "$latest" ] && ! $force; then
            log "$app is up to date"
            exit 0
        fi
        acquire_lock
        prepare "$repo" "$run_id" "$latest" "$artifact" || { fail_alert "无法准备新版本。"; exit 1; }
        relaunch=false
        if app_running "$app"; then
            answer="$(osascript -e "display dialog \"IGram 新版本（${latest:0:8}）已准备好。现在重启 IGram 安装吗？选择“退出后安装”会在你退出 IGram 后安装。\" with title \"IGram 更新\" buttons {\"退出后安装\", \"立即重启\"} default button \"立即重启\"" -e 'button returned of result' 2>/dev/null || true)"
            if [ "$answer" = "立即重启" ]; then
                relaunch=true
                terminate_app
                wait_for_exit "" "$app" 120 || { log "IGram did not quit; the update stays staged"; exit 1; }
            else
                log "waiting for IGram to quit"
                wait_for_exit "" "$app" 86400 || exit 1
            fi
        fi
        installed_target=""
        install_staged "$app" || { fail_alert "无法替换 IGram。"; exit 1; }
        notify "已更新到 ${latest:0:8}"
        if $relaunch; then
            open "$installed_target"
        fi
        ;;
esac
