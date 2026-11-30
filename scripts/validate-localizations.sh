#!/bin/bash
set -euo pipefail
BUNDLE="${1:?Usage: validate-localizations.sh RESOURCE_BUNDLE}"
# Swift Build emits a macOS bundle; native SwiftPM emits a flat resource bundle.
RESOURCE_ROOT="$BUNDLE"
if [ -d "$BUNDLE/Contents/Resources" ]; then
  RESOURCE_ROOT="$BUNDLE/Contents/Resources"
fi
for LANGUAGE in fr en; do
  plutil -lint "$RESOURCE_ROOT/$LANGUAGE.lproj/Localizable.strings"
done
