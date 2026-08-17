#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$ROOT/Build"
APP="$BUILD/ink Macintosh.app"
MODULE_CACHE="/private/tmp/codex-board-swift-module-cache"
SDK="$(xcrun --sdk macosx --show-sdk-path)"
MARKETING_VERSION="$(tr -d '[:space:]' < "$ROOT/VERSION")"
BUILD_NUMBER="$(tr -d '[:space:]' < "$ROOT/BUILD_NUMBER")"

TMP_BUILD="/private/tmp/ink-Macintosh-build"
TMP_APP="$TMP_BUILD/ink Macintosh.app"

mkdir -p "$BUILD" "$MODULE_CACHE" "$TMP_BUILD"
rm -rf "$TMP_APP" "$APP"
mkdir -p "$TMP_APP/Contents/MacOS" "$TMP_APP/Contents/Resources"

SOURCES=("$ROOT"/Sources/*.swift)

CLANG_MODULE_CACHE_PATH="$MODULE_CACHE" xcrun swiftc \
  -O \
  -parse-as-library \
  -sdk "$SDK" \
  -target arm64-apple-macosx13.0 \
  -module-cache-path "$MODULE_CACHE" \
  -framework AppKit \
  -framework SwiftUI \
  -framework CoreGraphics \
  -framework CoreText \
  -framework ImageIO \
  -framework EventKit \
  -framework AVFoundation \
  -framework Vision \
  -framework UniformTypeIdentifiers \
  -o "$TMP_APP/Contents/MacOS/inkMacintosh" \
  "${SOURCES[@]}"

cp "$ROOT/Info.plist" "$TMP_APP/Contents/Info.plist"
cp "$ROOT/PkgInfo" "$TMP_APP/Contents/PkgInfo"
cp "$ROOT/Resources/AppIcon.icns" "$TMP_APP/Contents/Resources/AppIcon.icns"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $MARKETING_VERSION" "$TMP_APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$TMP_APP/Contents/Info.plist"
find "$TMP_APP" -name "._*" -delete 2>/dev/null || true
dot_clean -m "$TMP_APP" 2>/dev/null || true
xattr -cr "$TMP_APP" 2>/dev/null || true
codesign --force --deep --sign - "$TMP_APP" >/dev/null

cp -R "$TMP_APP" "$APP"
xattr -cr "$APP" 2>/dev/null || true

echo "Built $APP (version $MARKETING_VERSION, build $BUILD_NUMBER)"
