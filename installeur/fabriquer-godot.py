"""Fabrique le lot complet de campagne sur le runner Windows de distribution."""
import hashlib
import os
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from urllib.request import urlopen
import zipfile

ROOT = Path(__file__).resolve().parents[1]
OUTILS = ROOT / 'prototypes/campagne31/outils'
INSTALL = ROOT / 'installeur'


def obtenir(src, cible, sha):
    with urlopen(src, timeout=120) as reponse, cible.open('xb') as flux:
        shutil.copyfileobj(reponse, flux)
    with cible.open('rb') as flux:
        if hashlib.file_digest(flux, 'sha256').hexdigest() != sha:
            raise ValueError("Empreinte inattendue de " + cible.name)


def construire(d):
    moteur = 'Godot_v4.7.2-stable_win64.exe'
    node = 'node-v22.24.0-win-x64'
    obtenir('https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/'
            + moteur + '.zip', d / 'moteur.zip',
            '731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953')
    with zipfile.ZipFile(d / 'moteur.zip') as z:
        z.extract(moteur, d)
    licences = 'https://raw.githubusercontent.com/godotengine/godot/4.7.2-stable/'
    obtenir(licences + 'LICENSE.txt', d / 'Godot-LICENSE.txt',
            'b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80')
    obtenir(licences + 'COPYRIGHT.txt', d / 'Godot-Tiers.txt',
            'cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d')
    obtenir('https://nodejs.org/dist/v22.24.0/' + node + '.zip', d / 'node.zip',
            '4263b6f719b291ceec663d4416100e745429f3981e76eb97d362409e635e3366')
    with zipfile.ZipFile(d / 'node.zip') as z:
        for f in ('node.exe', 'LICENSE'):
            z.extract(node + '/' + f, d)
    # Les scripts d'export travaillent sur leurs propres fichiers de la copie CI.
    env = dict(os.environ, PYTHONUTF8='1', NODE_PATH=str(d / 'node_modules'),
               BNW_MONDE=str(d / 'monde'), BNW_MESURES=str(d / 'mesures'),
               PLAYWRIGHT_BROWSERS_PATH=str(d / 'navigateur'))
    for cle in ['BNW_VERSION', 'BNW_CANAL', 'BUILD_SHA']:
        env.pop(cle, None)

    def lancer(*args):
        subprocess.run([str(a) for a in args], cwd=ROOT, env=env, check=True)

    lancer(shutil.which('npm.cmd'), 'install', '--ignore-scripts', '--prefix', d,
           '--no-package-lock', '--no-save', '--no-audit', '--no-fund', 'playwright@1.63.0')
    exe = d / node / 'node.exe'
    lancer(exe, d / 'node_modules/playwright/cli.js', 'install', '--only-shell', 'chromium')
    lancer(sys.executable, ROOT / 'outils/hors-ligne.py', INSTALL / 'vendor', d / 'monde')
    lancer(exe, OUTILS / 'geographie.cjs')
    lancer(exe, OUTILS / 'terroirs.cjs')
    lancer(sys.executable, OUTILS / 'portable.py', '--monde', d / 'monde',
           '--modules', d / 'node_modules', '--chromium', d / 'navigateur',
           '--godot', d / moteur, '--node', exe, '--licences', d, '--destination', d / 'lot')
    sortie = INSTALL / 'sortie'
    lancer(sys.executable, INSTALL / 'paquet-godot.py', d / 'lot', sortie)
    [archive] = sortie.glob('BNW-Godot-v1-*.zip')
    _, _, _, numero, empreinte = archive.stem.split('-')
    fiche = {'canal': os.getenv('BNW_CANAL', 'stable'), 'godot': {'numero': numero, 'empreinte': empreinte}}
    (INSTALL / 'lanceur/edition.json').write_text(json.dumps(fiche), encoding='utf8')
    # Indique aux anciens clients que cette édition requiert le nouveau lanceur.
    (sortie / 'BNW-jeu-godot-v1.json').write_text(json.dumps(fiche), encoding='utf8')
    shutil.move(d / 'lot', INSTALL / 'godot-inclus')


if __name__ == '__main__':
    if os.name != 'nt' or os.getenv('GITHUB_ACTIONS') != 'true' or os.getenv('RUNNER_ENVIRONMENT') != 'github-hosted':
        sys.exit('Réservé au runner Windows vierge de GitHub Actions.')
    with tempfile.TemporaryDirectory(dir=os.environ['RUNNER_TEMP']) as tmp:
        construire(Path(tmp))
