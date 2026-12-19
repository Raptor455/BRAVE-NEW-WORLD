"""Archive du canal Godot v1. Le ZIP ne contient ni profil ni copie de partie."""
from pathlib import Path
import argparse
import hashlib
import json
import re
import zipfile

# À avancer indépendamment de Classique, uniquement si la campagne change.
VERSION = "251.1.0"


def empreinte(fichier):
    with fichier.open('rb') as flux:
        return hashlib.file_digest(flux, 'sha256').hexdigest()


def fabriquer(source, sortie, version):
    if not re.fullmatch(r'[1-9]\d{0,7}(?:\.(?:0|[1-9]\d{0,7})){2}', version):
        raise ValueError("Numéro de version Godot invalide")
    index = source / 'empreintes.json'
    liste = json.loads(index.read_bytes())
    fichiers = {str(p.relative_to(source).as_posix()) for p in source.rglob('*') if p.is_file()}
    if fichiers != set(liste) | {'empreintes.json'} or len(liste) > 12000:
        raise ValueError("Le contenu du lot a changé depuis sa fabrication")
    if any(n.startswith('Archives/') and n != 'Archives/Lisez-moi.txt' for n in liste):
        raise ValueError("Une partie privée ne peut pas être distribuée")
    if liste['Campagne/moteur/godot.exe'] != 'ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424':
        raise ValueError("Moteur Godot incompatible")
    if any(n != 'Campagne/moteur/godot.exe' and re.search(r'\.(exe|dll|com|scr|ps1|bat|cmd)$', n, re.I)
           and not re.fullmatch(r'[^/]+\.cmd', n) for n in liste):
        raise ValueError("Le lot ne doit contenir aucun autre exécutable que Godot")
    for nom, attendu in liste.items():
        fichier = source / nom
        if fichier.is_symlink() or fichier.stat().st_size >= 256 * 1024**2 or empreinte(fichier) != attendu:
            raise ValueError("Fichier inattendu " + nom)
    sortie.mkdir(parents=True, exist_ok=True)
    cible = sortie / f'BNW-Godot-v1-{version}-{empreinte(index)}.zip'
    with zipfile.ZipFile(cible, 'x', zipfile.ZIP_DEFLATED, compresslevel=4) as z:
        for nom in sorted(fichiers):
            z.write(source / nom, 'BNW-Godot/' + nom)
    if cible.stat().st_size > 1024**3 or index.stat().st_size >= 1024**2:
        raise ValueError("Lot trop volumineux pour la version 1")
    print(cible.name, empreinte(cible), len(liste), 'fichiers vérifiés')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('sortie', type=Path)
    parser.add_argument('--version', default=VERSION)
    args = parser.parse_args()
    fabriquer(args.source, args.sortie, args.version)
