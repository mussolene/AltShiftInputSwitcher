#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
INFO_PLIST="$ROOT_DIR/Info.plist"

default_version="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$INFO_PLIST")"
commit_count="$(git -C "$ROOT_DIR" rev-list --count HEAD 2>/dev/null || echo 1)"

normalize_version() {
    local raw="${1#v}"

    if [[ ! "$raw" =~ '^[0-9]+[.][0-9]+[.][0-9]+$' ]]; then
        echo "Invalid app version '$1'. Expected vX.Y.Z or X.Y.Z." >&2
        return 1
    fi

    echo "$raw"
}

resolve_app_version() {
    if [[ -n "${APP_VERSION:-}" ]]; then
        normalize_version "$APP_VERSION"
        return
    fi

    if [[ "${GITHUB_REF_TYPE:-}" == "tag" && -n "${GITHUB_REF_NAME:-}" ]]; then
        normalize_version "$GITHUB_REF_NAME"
        return
    fi

    local exact_tag=""
    exact_tag="$(git -C "$ROOT_DIR" describe --tags --exact-match --match 'v[0-9]*.[0-9]*.[0-9]*' HEAD 2>/dev/null || true)"
    if [[ -n "$exact_tag" ]]; then
        normalize_version "$exact_tag"
        return
    fi

    normalize_version "$default_version"
}

resolve_build_number() {
    local raw="${BUILD_NUMBER:-${GITHUB_RUN_NUMBER:-$commit_count}}"

    if [[ ! "$raw" =~ '^[0-9]+([.][0-9]+){0,2}$' ]]; then
        echo "Invalid build number '$raw'. Expected one to three dot-separated integers." >&2
        return 1
    fi

    echo "$raw"
}

app_version="$(resolve_app_version)"
build_number="$(resolve_build_number)"

case "${1:-}" in
    --shell)
        echo "APP_VERSION=$app_version"
        echo "BUILD_NUMBER=$build_number"
        ;;
    *)
        echo "$app_version ($build_number)"
        ;;
esac
