#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export CLANG_MODULE_CACHE_PATH="$PWD/.build/ModuleCache"
CONFIGURATION="${CONFIGURATION:-release}"
swift build --cache-path "$PWD/.build/cache" -c "$CONFIGURATION" --arch arm64
BIN_DIR="$(swift build --cache-path "$PWD/.build/cache" -c "$CONFIGURATION" --arch arm64 --show-bin-path)"
APP="$PWD/dist/Upmantle.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/upmantle-cli" "$APP/Contents/MacOS/upmantle"
ln -sfn upmantle "$APP/Contents/MacOS/mac-updater"
cp "$BIN_DIR/Upmantle" "$APP/Contents/MacOS/UpmantleApp"
# SwiftPM localized resources must travel with the app and its embedded CLI.
for RESOURCE in "$BIN_DIR"/*.bundle; do
    [ -d "$RESOURCE" ] || continue
    ditto "$RESOURCE" "$APP/Contents/Resources/$(basename "$RESOURCE")"
done
for LANGUAGE in fr en; do
    plutil -lint "$APP/Contents/Resources/Upmantle_MacUpdaterCore.bundle/Contents/Resources/$LANGUAGE.lproj/Localizable.strings"
done
cp scripts/Info.plist "$APP/Contents/Info.plist"
if [ -n "${APP_VERSION:-}" ]; then
  if [[ ! "$APP_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    printf 'APP_VERSION doit respecter X.Y.Z\n' >&2
    exit 1
  fi
  /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $APP_VERSION" "$APP/Contents/Info.plist"
  /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $APP_VERSION" "$APP/Contents/Info.plist"
fi
./scripts/prepare-sparkle.sh
HELPER="$APP/Contents/Helpers/MacUpdaterSparkle.app"
mkdir -p "$HELPER/Contents/MacOS" "$HELPER/Contents/Frameworks" "$APP/Contents/Resources/Licenses"
cp packaging/sparkle/Info.plist "$HELPER/Contents/Info.plist"
ditto .build/sparkle-sdk/Sparkle.framework "$HELPER/Contents/Frameworks/Sparkle.framework"
cp .build/sparkle-sdk/LICENSE "$APP/Contents/Resources/Licenses/Sparkle-LICENSE.txt"
swiftc -swift-version 5 -O -target arm64-apple-macos14.0 \
  -F .build/sparkle-sdk -framework Sparkle \
  -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
  packaging/sparkle/SparkleBridge.swift -o "$HELPER/Contents/MacOS/mac-updater-sparkle"
codesign --force --sign "${SIGN_IDENTITY:--}" "$HELPER"
"$HELPER/Contents/MacOS/mac-updater-sparkle" --self-test
./scripts/build-icons.sh
cp scripts/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign "${SIGN_IDENTITY:--}" "$APP/Contents/MacOS/upmantle"
codesign --verify --strict "$APP/Contents/MacOS/upmantle"
codesign --force --sign "${SIGN_IDENTITY:--}" "$APP"
codesign --verify --deep --strict "$APP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$PWD/dist/Upmantle-arm64.zip"
./scripts/build-dmg.sh
printf 'Application : %s\n' "$APP"
