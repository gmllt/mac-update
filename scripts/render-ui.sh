#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
OUTPUT="${1:-/tmp/mac-updater-ui}"
if [ "$#" -gt 0 ]; then shift; fi
export CLANG_MODULE_CACHE_PATH="$PWD/.build/ModuleCache"
swift build -c debug --cache-path "$PWD/.build/cache" "$@"
BIN_DIR="$(swift build -c debug --cache-path "$PWD/.build/cache" --show-bin-path "$@")"
"$BIN_DIR/MacUpdater" --render-ui-previews "$OUTPUT"
