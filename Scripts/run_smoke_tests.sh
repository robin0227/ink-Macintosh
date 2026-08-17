#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MODULE_CACHE="/private/tmp/codex-board-swift-module-cache"
SDK="$(xcrun --sdk macosx --show-sdk-path)"
mkdir -p "$MODULE_CACHE"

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
  -o /private/tmp/codex-board-smoke-tests \
  "$ROOT/Sources/CodexPetService.swift" \
  "$ROOT/Sources/Models.swift" \
  "$ROOT/Sources/QRCodeScanner.swift" \
  "$ROOT/Sources/RetroDisplayRenderer.swift" \
  "$ROOT/Sources/Services.swift" \
  "$ROOT/Scripts/SmokeTests.swift"

/private/tmp/codex-board-smoke-tests
