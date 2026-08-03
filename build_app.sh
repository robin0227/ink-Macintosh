#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$ROOT/Build"
APP="$BUILD/ink Macintosh.app"
MODULE_CACHE="/private/tmp/codex-board-swift-module-cache"
SDK="$(xcrun --show-sdk-path)"
MARKETING_VERSION="$(tr -d '[:space:]' < "$ROOT/VERSION")"
BUILD_NUMBER="$(tr -d '[:space:]' < "$ROOT/BUILD_NUMBER")"

mkdir -p "$BUILD" "$MODULE_CACHE"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

SOURCES=("$ROOT"/Sources/*.swift)

CLANG_MODULE_CACHE_PATH="$MODULE_CACHE" swiftc \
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
  -o "$APP/Contents/MacOS/inkMacintosh" \
  "${SOURCES[@]}"

cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/PkgInfo" "$APP/Contents/PkgInfo"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $MARKETING_VERSION" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"
codesign --force --deep --sign - "$APP" >/dev/null

echo "Built $APP (version $MARKETING_VERSION, build $BUILD_NUMBER)"
