"""Copie de développement Windows, sans installation ni téléchargement."""
import argparse
from pathlib import Path
import shutil
import hashlib
import json
import re

def fichiers(source, cible):
    shutil.copytree(source, cible, ignore=shutil.ignore_patterns("*.log", "__pycache__", ".links", "DEPENDENCIES_VALIDATED"))

RACINE = ("project.godot", "atlas_militaire.gd", "calendrier.gd", "geographie.gd", "gravures.gd",
          "paysage.gd", "relief.gdshader", "terrain.gd", "voiles.gd")
# Planches de figurines que dessine le calque des armées (affichage/calques/40_armees.gd).
FIGURINES = ("infanterie", "piquiers", "cuirassiers", "legers")


REFERENCE = re.compile(r'(preload|load)\(\s*"res://([^"%]+\.(?:gd|gdshader|tscn|tres))"')


def completer_scripts(src, projet):
    """Ajoute les scripts que le code copié charge et que RACINE a oubliés.

    Un calque qui précharge un script de la racine absent du paquet ne se charge
    pas chez le joueur (lot 233.0.149 : villes gravées absentes, bourgs180.gd manquait).
    Un preload introuvable aussi dans le dépôt arrête la fabrication.
    """
    vus = set()
    while True:
        a_voir = [f for f in projet.rglob("*") if f.suffix in (".gd", ".tscn") and f not in vus
                  and "moteur" not in f.relative_to(projet).parts]
        if not a_voir:
            return
        for f in a_voir:
            vus.add(f)
            for genre, chemin in REFERENCE.findall(f.read_text(encoding="utf8")):
                if (projet / chemin).exists():
                    continue
                if (src / chemin).is_file():
                    (projet / chemin).parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(src / chemin, projet / chemin)
                elif genre == "preload":
                    raise ValueError(f"{f.relative_to(projet)} précharge {chemin}, introuvable")


def creer(args):
    src = Path(__file__).resolve().parents[1]
    out = args.destination.resolve()
    projet = out / "Campagne"
    moteur = projet / "moteur"
    if out.exists():
        raise ValueError("Choisir un nouveau dossier pour l’édition portable.")
    manifeste = json.loads((args.monde / "empreintes.json").read_text(encoding="utf8"))
    # Seul le relief de l'édition hors ligne (carte/monde, lu par geographie.gd) sert
    # au jeu : la page web, Node et le navigateur ne vont plus dans le paquet.
    relief = [nom for nom in manifeste if nom.startswith("carte/monde/")]
    if not any(nom.endswith("/relief6.png.js") for nom in relief):
        raise ValueError("Relief de l’édition hors ligne absent")
    for nom in relief:
        source = args.monde / nom
        if hashlib.sha256(source.read_bytes()).hexdigest() != manifeste[nom]:
            raise ValueError("Relief de l’édition hors ligne incomplet ou altéré")
        cible = moteur / "monde" / nom
        cible.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, cible)
    # Seuls les scripts de la racine que la nouvelle partie charge encore ; l'ancienne
    # campagne (campagne.tscn et ses scripts numérotés) reste dans le dépôt, hors paquet.
    for nom in RACINE:
        shutil.copyfile(src / nom, projet / nom)
    (projet / "art_militaire").mkdir()
    for planche in sorted((src / "art_militaire").glob("*.png")):
        if planche.stem.split("-")[-1] in FIGURINES:
            shutil.copyfile(planche, projet / "art_militaire" / planche.name)
    if len(list((projet / "art_militaire").iterdir())) < 4 * len(FIGURINES):
        raise ValueError("Planches de figurines incomplètes dans art_militaire/")
    # Nouvelle architecture : simulation, commandes et affichage, avec leurs sous-dossiers.
    for dossier in ("simulation", "commandes", "affichage"):
        if (src / dossier).is_dir():
            shutil.copytree(src / dossier, projet / dossier,
                            ignore=shutil.ignore_patterns("*.md", "*.uid", "*.import"))
    completer_scripts(src, projet)
    donnees = src / "donnees"
    index = json.loads((donnees / "reperes.json").read_text(encoding="utf8"))
    for n in index["cites"]:
        if not (donnees / "villes" / f"{n['i']}.png").is_file():
            raise ValueError(f"Plan manquant pour {n['nom']}")
    for nom in ("monde.json", "traces.json", "foret.png", "arbres.png", "exploration.png",
                "provinces.png", "terroirs.json", "fermes.dat", "pieces.png", "villages.png", "passages.png"):
        if not (donnees / nom).is_file():
            raise ValueError(f"Il manque {nom}. Exécuter les exports geographie.cjs et terroirs.cjs.")
    fichiers(donnees, projet / "donnees")
    (out / "Archives").mkdir()
    (out / "Archives" / "Lisez-moi.txt").write_text(
        "Ce dossier est réservé aux copies de parties.\n", encoding="utf8")
    shutil.copyfile(src.parent / "outils" / "carte" / "FORMAT.md", moteur / "Carte-sources.md")
    (moteur / ".gdignore").touch()
    shutil.copyfile(args.godot, moteur / "godot.exe")
    for nom in ["Godot-LICENSE.txt", "Godot-Tiers.txt"]:
        shutil.copyfile(args.licences / nom, moteur / nom)
    # Le jeu ne lance que Godot : ni Node, ni navigateur, ni paramètre libre.
    (out / "Jouer.cmd").write_text(r"""@echo off
setlocal
set "PROJET=%~dp0Campagne"
start "" "%PROJET%\moteur\godot.exe" --path "%PROJET%"
""", encoding="ascii", newline="\r\n")
    shutil.copyfile(src / "JOUER.txt", out / "Lisez-moi.txt")
    contenu = {p.relative_to(out).as_posix():hashlib.sha256(p.read_bytes()).hexdigest()
               for p in sorted(out.rglob("*")) if p.is_file()}
    (out / "empreintes.json").write_text(json.dumps(contenu, indent=2),encoding="utf8")
    print(len(contenu), "fichiers vérifiés et assemblés")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for param in ["monde", "godot", "licences", "destination"]:
        parser.add_argument("--"+param, type=Path, required=True)
    creer(parser.parse_args())
