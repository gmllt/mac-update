#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export CLANG_MODULE_CACHE_PATH="$PWD/.build/ModuleCache"
mkdir -p .build/artwork packaging/artwork
swiftc -swift-version 5 -module-cache-path "$CLANG_MODULE_CACHE_PATH" Sources/MacUpdater/BrandArtwork.swift scripts/make-icon.swift -o .build/artwork/make-icon
.build/artwork/make-icon .build/artwork/AppIcon.iconset packaging/artwork
iconutil -c icns .build/artwork/AppIcon.iconset -o scripts/AppIcon.icns
