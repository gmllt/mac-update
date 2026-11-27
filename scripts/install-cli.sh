#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
CLI="$PWD/dist/Mac Updater.app/Contents/MacOS/mac-updater"
if [ ! -x "$CLI" ]; then printf 'Compiler avec ./scripts/build-app.sh avant installation.\n' >&2; exit 1; fi
mkdir -p "$HOME/.local/bin"
DEST="$HOME/.local/bin/mac-updater"
if [ -e "$DEST" ] || [ -L "$DEST" ]; then
  if [ -L "$DEST" ] && [ "$(readlink "$DEST")" = "$CLI" ]; then exit 0; fi
  printf 'Refus de remplacer un fichier existant : %s\n' "$DEST" >&2; exit 1
fi
ln -s "$CLI" "$DEST"
printf 'Commande installée : %s\n' "$DEST"
