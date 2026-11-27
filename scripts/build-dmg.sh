#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
APP="$PWD/dist/Mac Updater.app"
DMG="$PWD/dist/Mac-Updater-arm64.dmg"
if [ ! -x "$APP/Contents/MacOS/MacUpdater" ] || [ ! -x "$APP/Contents/MacOS/mac-updater" ]; then
  printf 'Compiler avec ./scripts/build-app.sh avant de créer le DMG.\n' >&2
  exit 1
fi
codesign --verify --deep --strict "$APP"
STAGING_DIR="$(mktemp -d "${TMPDIR:-/tmp}/mac-updater-dmg.XXXXXX")"
trap 'rm -rf "$STAGING_DIR"' EXIT
# ditto preserves the signed bundle and its permissions.
ditto "$APP" "$STAGING_DIR/Mac Updater.app"
ln -s /Applications "$STAGING_DIR/Applications"
cat > "$STAGING_DIR/Installation.txt" <<'NOTES'
Mac Updater — Apple Silicon, macOS 14 minimum

Glisser Mac Updater.app vers Applications, ou vers ~/Applications pour une
installation personnelle si la politique de votre entreprise le permet.
Éjecter ensuite cette image disque et lancer la copie installée.

Cette version est signée localement (ad hoc), sans notarisation Apple.
Respecter les règles de votre entreprise ; ne pas contourner Gatekeeper.

La CLI native est incluse dans Mac Updater.app/Contents/MacOS/mac-updater.
Après installation dans /Applications, afficher son aide depuis Terminal :
"/Applications/Mac Updater.app/Contents/MacOS/mac-updater" --help

Ce disque ne lance aucun installateur, aucune mise à jour et aucun nettoyage.
NOTES
hdiutil create -volname "Mac Updater" -srcfolder "$STAGING_DIR" -fs HFS+ -format UDZO -ov "$DMG"
hdiutil verify "$DMG"
(
  cd dist
  if [ -f Mac-Updater-arm64.zip ]; then
    shasum -a 256 Mac-Updater-arm64.zip Mac-Updater-arm64.dmg > SHA256SUMS
  else
    shasum -a 256 Mac-Updater-arm64.dmg > SHA256SUMS
  fi
)
printf 'Image disque : %s\n' "$DMG"
