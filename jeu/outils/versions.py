"""Déploiement local et réversible d'éditions hors ligne dans un bac dédié.

Aucune mise à jour système. Les fichiers d'une édition sont immuables, les
profils du bac restent séparés. La bascule du lanceur est le point de validation
unique. Son empreinte de transaction renvoie au journal de toutes les bascules.
"""
import argparse
from contextlib import contextmanager
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import tempfile


MARQUE = b"BNW bac local 1\n"
SHA = re.compile(r"[0-9a-f]{64}")
LABEL = re.compile(r"[a-zA-Z0-9][a-zA-Z0-9_-]{0,31}")
RESERVES = {"CON", "NUL", "AUX", "PRN", "CONIN$", "CONOUT$"}
RESERVES.update(x + str(i) for x in ("LPT", "COM") for i in range(10))


def somme(contenu):
    return hashlib.sha256(contenu).hexdigest()


def objet(paires):
    resultat = {}
    for k, v in paires:
        if k in resultat:
            raise ValueError(f"Entrée en double · {k}")
        resultat[k] = v
    return resultat


def etiquette(nom):
    if not isinstance(nom, str) or not LABEL.fullmatch(nom) or nom.upper() in RESERVES:
        raise ValueError("Nom d’édition invalide")
    return nom


def local(p):
    """Refuser un lien ou une jonction, y compris avec un point de réanalyse."""
    info = p.lstat()
    if stat.S_ISLNK(info.st_mode) or getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT:
        raise ValueError(f"Lien ou jonction interdit dans le bac · {p}")
    return p


def sous_dossier(p):
    p.mkdir(exist_ok=True)
    return local(p)


def chemin(nom):
    morceaux = nom.split("/")
    for element in morceaux:
        if (not element or element.endswith((".", " ")) or
                element.split(".")[0].upper() in RESERVES or
                any(c in '<>:"\\|?*' or ord(c) < 32 for c in element)):
            raise ValueError(f"Chemin de manifeste invalide · {nom}")
    return Path(*morceaux)


def verifier(edition, attendu=None):
    """Vérifier tout le contenu avant de le copier ou de le réactiver."""
    racine = local(Path(edition)).resolve(strict=True)
    contenu = local(racine / "empreintes.json").read_bytes()
    empreinte = somme(contenu)
    if attendu is not None and empreinte != attendu:
        raise ValueError("Le manifeste ne correspond pas à l’empreinte attendue")
    manifeste = json.loads(contenu, object_pairs_hook=objet)
    if not isinstance(manifeste, dict) or "Jouer.cmd" not in manifeste or "empreintes.json" in manifeste:
        raise ValueError("Manifeste incomplet")
    noms = set()
    for nom, valeur in manifeste.items():
        chemin(nom)
        if nom.casefold() in noms or not isinstance(valeur, str) or not SHA.fullmatch(valeur):
            raise ValueError(f"Empreinte ou nom ambigu · {nom}")
        noms.add(nom.casefold())
    verifies = set()
    for p in racine.rglob("*"):
        local(p)
        if p.is_dir():
            continue
        nom = p.relative_to(racine).as_posix()
        if nom == "empreintes.json":
            continue
        if nom not in manifeste:
            # Les copies de parties restent dans leur répertoire d'origine.
            # Elles ne font jamais partie d'un déploiement de programme.
            if p.parent == racine / "Archives" and p.suffix.casefold() == ".json":
                continue
            # Cache de vérification régénéré au premier lancement de Playwright.
            if nom.startswith("Campagne/moteur/chromium/") and p.name == "DEPENDENCIES_VALIDATED":
                continue
            raise ValueError(f"Fichier absent du manifeste · {nom}")
        with p.open("rb") as flux:
            if hashlib.file_digest(flux, "sha256").hexdigest() != manifeste[nom]:
                raise ValueError(f"Fichier altéré · {nom}")
        verifies.add(nom)
    if len(verifies) != len(manifeste):
        raise ValueError(f"Fichier manquant · {next(iter(manifeste.keys() - verifies))}")
    return empreinte, manifeste


@contextmanager
def verrou(bac, initialiser=False):
    p = Path(bac).resolve()
    marque = p / ".bac-bnw"
    if initialiser:
        p.mkdir(parents=True, exist_ok=True)
        if not any(p.iterdir()):
            with marque.open("xb") as f:
                f.write(MARQUE)
    if not marque.exists() or local(marque).read_bytes() != MARQUE:
        raise ValueError("Choisir un dossier vide ou un bac BNW existant")
    with marque.open("r+b") as f:
        if os.name == "nt":
            import msvcrt
            msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
        else:
            import fcntl
            fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
        for nom in ("ed", "journal", "profils"):
            sous_dossier(p / nom)
        for nom in ("Roaming", "Local"):
            sous_dossier(p / "profils" / nom)
        yield p


def lanceur(reference, ligne):
    nom = etiquette(ligne["version"])
    code = ligne["empreinte"]
    if not SHA.fullmatch(code) or not SHA.fullmatch(reference):
        raise ValueError("Journal illisible")
    return "\r\n".join([
        "@echo off",
        f"rem BNW-LOCAL {reference}",
        "setlocal DisableDelayedExpansion",
        "if defined BNW_AFFICHER_VERSION goto version",
        'set "APPDATA=%~dp0profils\\Roaming"',
        'set "LOCALAPPDATA=%~dp0profils\\Local"',
        'set "BNW_COOP="',
        rf'"%~dp0ed\{nom}\Jouer.cmd"',
        "exit /b %errorlevel%",
        ":version",
        f"echo {nom} {code}",
        "exit /b 0",
        ""
    ]).encode("ascii")


def lire(p, reference):
    if not isinstance(reference, str) or not SHA.fullmatch(reference):
        raise ValueError("Référence d’activation invalide")
    donnees = local(p / "journal" / (reference + ".json")).read_bytes()
    if somme(donnees) != reference:
        raise ValueError("Journal d’activation altéré")
    return json.loads(donnees)


def courant(p):
    fichier = p / "Jouer.cmd"
    if not fichier.exists():
        if fichier.is_symlink():
            raise ValueError("Lanceur invalide")
        return None, None
    contenu = local(fichier).read_bytes()
    repere = re.search(rb"\r\nrem BNW-LOCAL ([a-f0-9]{64})\r\n", contenu)
    if not repere:
        raise ValueError("Refus de remplacer un lanceur étranger au bac")
    reference = repere[1].decode("ascii")
    ligne = lire(p, reference)
    if contenu != lanceur(reference, ligne):
        raise ValueError("Lanceur modifié depuis la dernière activation")
    return reference, ligne


def basculer(p, action, version, empreinte, precedent, retour):
    ligne = {"date": datetime.now(timezone.utc).isoformat(), "action": action,
             "version": version, "empreinte": empreinte, "precedent": precedent, "retour": retour}
    contenu = json.dumps(ligne, sort_keys=True, indent=2).encode("utf8")
    reference = somme(contenu)
    nouveau = lanceur(reference, ligne)
    with (p / "journal" / (reference + ".json")).open("xb") as f:
        f.write(contenu)
        f.flush()
        os.fsync(f.fileno())
    # Le lanceur existant reste valide même si la publication est interrompue.
    with tempfile.TemporaryDirectory(dir=p, prefix="tmp-") as tmp:
        cible = Path(tmp) / "Jouer.cmd"
        with cible.open("xb") as f:
            f.write(nouveau)
            f.flush()
            os.fsync(f.fileno())
        os.replace(cible, p / "Jouer.cmd")
    return ligne


def installer(bac, source, version, attendu=None):
    version = etiquette(version)
    source = local(Path(source)).resolve(strict=True)
    cible = Path(bac).resolve()
    if cible.is_relative_to(source) or source.is_relative_to(cible):
        raise ValueError("La source et le bac doivent être séparés")
    empreinte, manifeste = verifier(source, attendu)
    with verrou(cible, initialiser=True) as p:
        precedent, ligne = courant(p)
        destination = p / "ed" / version
        if destination.exists():
            verifier(destination, empreinte)
        else:
            with tempfile.TemporaryDirectory(dir=p, prefix="lot-") as tmp:
                chantier = Path(tmp) / "ed"
                chantier.mkdir()
                for nom in [*manifeste, "empreintes.json"]:
                    fichier = chantier / nom
                    fichier.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(local(source / nom), fichier)
                verifier(chantier, empreinte)
                chantier.rename(destination)
        if ligne and ligne["version"] == version:
            return ligne
        return basculer(p, "installer", version, empreinte, precedent, precedent)


def revenir(bac):
    with verrou(bac) as p:
        precedent, ligne = courant(p)
        if not ligne or not ligne["retour"]:
            raise ValueError("Aucune édition précédente")
        cible = lire(p, ligne["retour"])
        version = etiquette(cible["version"])
        verifier(p / "ed" / version, cible["empreinte"])
        return basculer(p, "retour", version, cible["empreinte"], precedent, cible["retour"])


def historique(bac):
    with verrou(bac) as p:
        reference, ligne = courant(p)
        journal = []
        while reference:
            journal.append(ligne)
            reference = ligne["precedent"]
            if reference:
                ligne = lire(p, reference)
        return journal


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    actions = ap.add_subparsers(dest="action", required=True)
    for action in ("installer", "verifier", "retour", "historique"):
        choix = actions.add_parser(action)
        if action != "verifier":
            choix.add_argument("--bac", type=Path, required=True)
        if action in ("installer", "verifier"):
            choix.add_argument("--source", type=Path, required=True)
            choix.add_argument("--empreinte", help="SHA256 attendu du fichier empreintes.json")
        if action == "installer":
            choix.add_argument("--version", required=True)
    args = ap.parse_args()
    try:
        if args.action == "verifier":
            signature, manifeste = verifier(args.source, args.empreinte)
            resultat = {"empreinte": signature, "fichiers": len(manifeste)}
        elif args.action == "installer":
            resultat = installer(args.bac, args.source, args.version, args.empreinte)
        elif args.action == "retour":
            resultat = revenir(args.bac)
        else:
            resultat = historique(args.bac)
        print(json.dumps(resultat, indent=2))
    except (OSError, ValueError) as erreur:
        ap.error(str(erreur))


if __name__ == "__main__":
    main()
