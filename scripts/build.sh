#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="AltShiftInputSwitcher"
BUNDLE_ID="com.maxon.AltShiftInputSwitcher"
CODE_SIGN_IDENTITY="${CODE_SIGN_IDENTITY:--}"
ARCHS="${ARCHS:-$(uname -m)}"
BUILD_DIR="$ROOT_DIR/build"
APP_DIR="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

"$ROOT_DIR/scripts/make_icon.py"
iconutil -c icns "$ROOT_DIR/Resources/AppIcon.iconset" -o "$RESOURCES_DIR/AppIcon.icns"

cp "$ROOT_DIR/Info.plist" "$CONTENTS_DIR/Info.plist"

eval "$("$ROOT_DIR/scripts/version.sh" --shell)"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $APP_VERSION" "$CONTENTS_DIR/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$CONTENTS_DIR/Info.plist"

arch_list=(${(z)ARCHS})
if (( ${#arch_list[@]} == 1 )); then
    swiftc "$ROOT_DIR/Sources/$APP_NAME/main.swift" -o "$MACOS_DIR/$APP_NAME"
else
    thin_bins=()
    for arch in "${arch_list[@]}"; do
        thin_bin="$BUILD_DIR/$APP_NAME-$arch"
        swiftc \
            -target "$arch-apple-macosx13.0" \
            "$ROOT_DIR/Sources/$APP_NAME/main.swift" \
            -o "$thin_bin"
        thin_bins+=("$thin_bin")
    done
    lipo -create "${thin_bins[@]}" -output "$MACOS_DIR/$APP_NAME"
fi

codesign_args=(
    --force
    --deep
    --options runtime
    --sign "$CODE_SIGN_IDENTITY"
    --identifier "$BUNDLE_ID"
    --entitlements "$ROOT_DIR/entitlements.plist"
)

if [[ "$CODE_SIGN_IDENTITY" != "-" ]]; then
    codesign_args+=(--timestamp)
fi

codesign "${codesign_args[@]}" "$APP_DIR"

echo "$APP_DIR"
