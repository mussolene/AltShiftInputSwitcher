#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="AltShiftInputSwitcher"
BUNDLE_ID="com.maxon.AltShiftInputSwitcher"
INSTALL_DIR="/Applications"
APP_DIR="$INSTALL_DIR/$APP_NAME.app"
LAUNCH_AGENT_DIR="$HOME/Library/LaunchAgents"
LAUNCH_AGENT_PLIST="$LAUNCH_AGENT_DIR/$BUNDLE_ID.plist"
LOG_DIR="$HOME/Library/Logs"
ERR_LOG="$LOG_DIR/alt-shift-input-switcher.err.log"

"$ROOT_DIR/scripts/build.sh" >/dev/null

launchctl bootout "gui/$UID" "$LAUNCH_AGENT_PLIST" 2>/dev/null || true
pkill -f "$APP_NAME" 2>/dev/null || true
mkdir -p "$LOG_DIR" "$LAUNCH_AGENT_DIR"
rm -f "$LAUNCH_AGENT_PLIST"
rm -rf "$APP_DIR"
ditto "$ROOT_DIR/build/$APP_NAME.app" "$APP_DIR"
codesign --force --deep --sign - \
    --identifier "$BUNDLE_ID" \
    --entitlements "$ROOT_DIR/entitlements.plist" \
    "$APP_DIR"

if [[ "${RESET_TCC:-0}" == "1" ]]; then
    tccutil reset Accessibility "$BUNDLE_ID" 2>/dev/null || true
    tccutil reset ListenEvent "$BUNDLE_ID" 2>/dev/null || true
fi

"$APP_DIR/Contents/MacOS/$APP_NAME" --request-permission || true
APP_DIR="$APP_DIR" APP_NAME="$APP_NAME" ERR_LOG="$ERR_LOG" python3 - <<'PY'
import os
import subprocess

app_dir = os.environ["APP_DIR"]
app_name = os.environ["APP_NAME"]
err_log = os.environ["ERR_LOG"]

with open(err_log, "ab", buffering=0) as stderr:
    subprocess.Popen(
        [os.path.join(app_dir, "Contents", "MacOS", app_name)],
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=stderr,
        start_new_session=True,
    )
PY
echo "$APP_DIR"
