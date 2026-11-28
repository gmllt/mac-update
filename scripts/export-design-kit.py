#!/usr/bin/env python3
"""Export the original Upmantle assets and rendered SwiftUI references as a ZIP."""
import argparse
from pathlib import Path
import shutil
import subprocess
import zipfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('previews', type=Path, help='Directory produced by --render-ui-previews')
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
output = root / 'dist' / 'design-kit'
# Only this script's generated staging directory is replaced.
if output.exists():
    shutil.rmtree(output)
(output / 'maquettes').mkdir(parents=True)
(output / 'assets').mkdir()
for path in (root / 'docs' / 'design').iterdir():
    if path.is_file():
        shutil.copy2(path, output / path.name)
for name in ['AppIcon.png', 'AppIcon-Dark.png', 'MenuBar-Light.png', 'MenuBar-Dark.png', 'MenuBar-Template.png', 'MenuBar-Preview.png']:
    shutil.copy2(root / 'packaging' / 'artwork' / name, output / 'assets' / name)
shutil.copy2(root / 'Sources' / 'MacUpdater' / 'BrandArtwork.swift', output / 'assets' / 'BrandArtwork.swift')
shutil.copytree(root / 'packaging' / 'Assets.xcassets', output / 'assets' / 'Assets.xcassets')
for appearance in ['light', 'dark']:
    for page in ['Tableau de bord', 'Mises à jour', 'Nettoyage', 'Brewfile', 'Historique', 'Paramètres']:
        # Native compositor captures include Liquid Glass layers; use them when available.
        choices = [args.previews / f'{appearance}-native-{page}.png', args.previews / f'{appearance}-{page}.png']
        source = next((p for p in choices if p.exists()), None)
        if source is None:
            raise SystemExit(f'Missing preview: {appearance} / {page}')
        subprocess.run(['sips', '-Z', '1440', str(source), '--out', str(output / 'maquettes' / f'{appearance}-{page}.png')], check=True, stdout=subprocess.DEVNULL)
    for scenario in ['menu', 'not-searched', 'no-updates', 'scan-error', 'apple-confirmation', 'compact']:
        source = args.previews / f'{appearance}-{scenario}.png'
        if source.exists():
            subprocess.run(['sips', '-Z', '1440', str(source), '--out', str(output / 'maquettes' / source.name)], check=True, stdout=subprocess.DEVNULL)
for appearance in ['light', 'dark']:
    source = root / 'docs' / 'images' / f'dashboard-{appearance}.png'
    if source.exists():
        subprocess.run(['sips', '-Z', '1440', str(source), '--out', str(output / 'maquettes' / f'{appearance}-accueil-reel.png')], check=True, stdout=subprocess.DEVNULL)
(output / 'LIRE-MOI.txt').write_text('UPMANTLE — KIT UX/UI\n\nCommencer par UX-UI.md, puis HANDOFF.md.\nmaquettes/ : écrans SwiftUI et états de démonstration, avec données fictives. Les fichiers accueil-reel montrent l’application compilée avec ses mesures locales. Les fenêtres de démonstration peuvent afficher des contrôles inactifs ; les captures réelles montrent leur couleur active.\nassets/ : icônes et source vectorielle Upmantle.\ntokens.json : valeurs visuelles de référence.\nLes fonctionnalités réelles et protections doivent être conservées.\n', encoding='utf-8')
archive = root / 'dist' / 'Upmantle-Design-Kit.zip'
with zipfile.ZipFile(archive, 'w', zipfile.ZIP_DEFLATED) as bundle:
    for path in sorted(output.rglob('*')):
        if path.is_file():
            bundle.write(path, Path('Upmantle-Design-Kit') / path.relative_to(output))
print(f'{archive} ({archive.stat().st_size / 1048576:.1f} MiB)')
