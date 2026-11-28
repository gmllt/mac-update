#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
CLI="$PWD/dist/Upmantle.app/Contents/MacOS/upmantle"
LEGACY="$PWD/dist/Mac Updater.app/Contents/MacOS/mac-updater"
if [ ! -x "$CLI" ]; then printf 'Compiler avec ./scripts/build-app.sh avant installation.\n' >&2; exit 1; fi
mkdir -p "$HOME/.local/bin"
# Validate both destinations before changing anything. Only replace this project's own links.
for NAME in upmantle mac-updater; do
  DEST="$HOME/.local/bin/$NAME"
  if [ -e "$DEST" ] || [ -L "$DEST" ]; then
    if [ ! -L "$DEST" ] || { [ "$(readlink "$DEST")" != "$CLI" ] && [ "$(readlink "$DEST")" != "$LEGACY" ]; }; then
      printf 'Refus de remplacer un fichier existant : %s\n' "$DEST" >&2; exit 1
    fi
  fi
done
for NAME in upmantle mac-updater; do
  DEST="$HOME/.local/bin/$NAME"
  ln -sfn "$CLI" "$DEST"
  printf 'Commande installée : %s\n' "$DEST"
done
