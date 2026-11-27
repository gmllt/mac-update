#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=2.10.1
SHA256=1a856d2a9edb8e628de88121d7be04cf0e2167f8641650b78fca00b14244cf27
ARCHIVE="$PWD/.build/sparkle-download/Sparkle-${VERSION}.tar.xz"
mkdir -p .build/sparkle-download .build/sparkle-sdk
if [ ! -f "$ARCHIVE" ]; then
  curl --fail --location --proto '=https' --tlsv1.2 \
    "https://github.com/sparkle-project/Sparkle/releases/download/${VERSION}/Sparkle-${VERSION}.tar.xz" \
    --output "$ARCHIVE"
fi
ACTUAL="$(shasum -a 256 "$ARCHIVE" | awk '{print $1}')"
if [ "$ACTUAL" != "$SHA256" ]; then printf 'Archive Sparkle : SHA-256 incorrect\n' >&2; exit 1; fi
tar -xf "$ARCHIVE" -C .build/sparkle-sdk ./Sparkle.framework ./LICENSE
