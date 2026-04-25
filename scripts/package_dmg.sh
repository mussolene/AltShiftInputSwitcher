#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="AltShiftInputSwitcher"
CODE_SIGN_IDENTITY="${CODE_SIGN_IDENTITY:--}"
BUILD_DIR="$ROOT_DIR/build"
APP_DIR="$BUILD_DIR/$APP_NAME.app"
DMG_ROOT="$BUILD_DIR/dmg-root"
DMG_PATH="$BUILD_DIR/$APP_NAME.dmg"
CHECKSUM_PATH="$DMG_PATH.sha256"

"$ROOT_DIR/scripts/build.sh" >/dev/null

rm -rf "$DMG_ROOT" "$DMG_PATH"
mkdir -p "$DMG_ROOT"
ditto "$APP_DIR" "$DMG_ROOT/$APP_NAME.app"
ln -s /Applications "$DMG_ROOT/Applications"

hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$DMG_ROOT" \
    -ov \
    -format UDZO \
    "$DMG_PATH" >/dev/null

if [[ "$CODE_SIGN_IDENTITY" != "-" ]]; then
    codesign --force --timestamp --sign "$CODE_SIGN_IDENTITY" "$DMG_PATH"
fi

APPLE_ID_VALUE="${NOTARY_APPLE_ID:-${APPLE_ID:-}}"
APPLE_TEAM_ID_VALUE="${NOTARY_TEAM_ID:-${APPLE_TEAM_ID:-}}"
APPLE_PASSWORD_VALUE="${NOTARY_PASSWORD:-${APPLE_PASSWORD:-}}"

if [[ -n "$APPLE_ID_VALUE" && -n "$APPLE_TEAM_ID_VALUE" && -n "$APPLE_PASSWORD_VALUE" ]]; then
    xcrun notarytool submit "$DMG_PATH" \
        --apple-id "$APPLE_ID_VALUE" \
        --team-id "$APPLE_TEAM_ID_VALUE" \
        --password "$APPLE_PASSWORD_VALUE" \
        --wait
    xcrun stapler staple "$DMG_PATH"
fi

shasum -a 256 "$DMG_PATH" > "$CHECKSUM_PATH"
echo "$DMG_PATH"
