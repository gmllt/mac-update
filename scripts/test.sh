#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Recent Command Line Tools ship Swift Testing, without XCTest.
PLUGIN="$(xcode-select -p)/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
ARGS=()
if [ -f "$PLUGIN" ]; then ARGS=(-Xswiftc -load-plugin-library -Xswiftc "$PLUGIN"); fi
export CLANG_MODULE_CACHE_PATH="$PWD/.build/ModuleCache"
swift test --disable-xctest --enable-swift-testing --cache-path "$PWD/.build/cache" "${ARGS[@]}" "$@"
