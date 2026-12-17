"""Copie de développement Windows, sans installation ni téléchargement."""
import argparse
from pathlib import Path
import shutil
import hashlib
import json

def fichiers(source, cible):
    shutil.copytree(source, cible, ignore=shutil.ignore_patterns("*.log", "__pycache__", ".links", "DEPENDENCIES_VALIDATED"))

def creer(args):
    src = Path(__file__).resolve().parents[1]
    out = args.destination.resolve()
    projet = out / "Campagne"
    moteur = projet / "moteur"
    if out.exists():
        raise ValueError("Choisir un nouveau dossier pour l’édition portable.")
    manifeste = json.loads((args.monde / "empreintes.json").read_text(encoding="utf8"))
    for nom, empreinte in manifeste.items():
        if hashlib.sha256((args.monde / nom).read_bytes()).hexdigest() != empreinte:
            raise ValueError("Copie de campagne incomplète ou altérée")
    moteur.mkdir(parents=True)
    for modele in ("*.gd", "*.gdshader", "*.tscn", "project.godot", "parcours*.json"):
        for f in src.glob(modele):
            shutil.copyfile(f, projet / f.name)
    # Nouvelle architecture : simulation, commandes et affichage, avec leurs sous-dossiers.
    for dossier in ("simulation", "commandes", "affichage"):
        if (src / dossier).is_dir():
            shutil.copytree(src / dossier, projet / dossier,
                            ignore=shutil.ignore_patterns("*.md", "*.uid", "*.import"))
    fichiers(src / "art_militaire", projet / "art_militaire")
    (projet / "atlas").mkdir()
    shutil.copyfile(src / "atlas" / "depart.json", projet / "atlas" / "depart.json")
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
    (projet / "outils").mkdir()
    for nom in ["campagne", "liaison", "simulation", "armees", "bataille", "conseil", "marine",
                "archives", "itineraires", "synchro", "buts", "depart", "registres", "passerelle", "economie102",
                "intendance113", "expeditions116", "couronnes120", "strategie130", "commandement150", "controle190", "missions200", "europe240"]:
        shutil.copyfile(src / "outils" / (nom+".cjs"), projet / "outils" / (nom+".cjs"))
    (out / "Archives").mkdir()
    (out / "Archives" / "Lisez-moi.txt").write_text(
        "Ce dossier reçoit les exports de campagne (F2). Pour importer une partie,\n"
        "déposez ici une copie sous le nom Importer.json. Conservez l’original.\n"
        "Campagne 1607 solo, hors bataille. Conservez toujours votre original.\n", encoding="utf8")
    shutil.copyfile(src.parent / "outils" / "carte" / "FORMAT.md", moteur / "Carte-sources.md")
    for nom in ["playwright", "playwright-core"]:
        fichiers(args.modules / nom, projet / "node_modules" / nom)
    for dossier in [moteur, projet / "node_modules"]:
        (dossier / ".gdignore").touch()
    for repertoire in args.chromium.glob("chromium*"):
        fichiers(repertoire, moteur / "chromium" / repertoire.name)
    fichiers(args.monde, moteur / "monde")
    shutil.copyfile(args.godot, moteur / "godot.exe")
    shutil.copyfile(args.node, moteur / "node.exe")
    shutil.copyfile(args.node.parent / "LICENSE", moteur / "Node-LICENSE.txt")
    for nom in ["Godot-LICENSE.txt", "Godot-Tiers.txt"]:
        shutil.copyfile(args.licences / nom, moteur / nom)
    # Pas de paramètres libres dans le lanceur. Le banc isolé active ses propres
    # options hors écran, et l'ouverture ordinaire utilise la même arborescence.
    environnement = r"""@echo off
setlocal
set "NODE_PATH="
set "NODE_OPTIONS="
set "BNW_NODE="
set "BNW_ARCHIVES_TEST="
set "BNW_COOP="
set "BNW_COOP_CANAL="
set "BNW_COOP_CLE="
set "PLAYWRIGHT_BROWSERS_PATH=%~dp0Campagne\moteur\chromium"
set "PROJET=%~dp0Campagne"
set "GODOT=%PROJET%\moteur\godot.exe"
set "NODE=%PROJET%\moteur\node.exe"
"""
    revue = environnement + r"""if "%BNW_CONTROLE_40%"=="1" goto controle
set "APPDATA=%APPDATA%\BNW-DA-M04"
set "LOCALAPPDATA=%LOCALAPPDATA%\BNW-DA-M04"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"
start "" "%GODOT%" --path "%PROJET%" --script res://revue_directe04.gd
exit /b
:controle
if not defined BNW_MESURES exit /b 2
"%GODOT%" --path "%PROJET%" --position -30000,-30000 --resolution 1600x900 --audio-driver Dummy --single-window --disable-crash-handler --script res://revue_directe04.gd -- --verification04
exit /b %errorlevel%
"""
    (out / "Revue-1000.cmd").write_text(revue, encoding="ascii", newline="\r\n")
    champ = revue.replace("BNW-DA-M04","BNW-DA-M07").replace("revue_directe04.gd\n","revue_directe04.gd -- --champ07\n").replace("--verification04","--verification04 --champ07")
    (out / "Deux-Ponts.cmd").write_text(champ, encoding="ascii", newline="\r\n")
    (out / "Jouer.cmd").write_text(environnement + r"""if "%BNW_CONTROLE_40%"=="1" goto essai
start "" "%GODOT%" --path "%PROJET%"
exit /b
:essai
if not defined BNW_MESURES exit /b 2
set "TEST=controle"
if "%BNW_TEST_COMPLET%"=="1" set "TEST=complet"
set "BNW_ARCHIVES_TEST=%BNW_MESURES%\copies"
"%GODOT%" --path "%PROJET%" --position -30000,-30000 --resolution 1600x900 --audio-driver Dummy --single-window --disable-crash-handler --log-file "%BNW_MESURES%\portable.log" -- --%TEST%
exit /b %errorlevel%
""", encoding="ascii", newline="\r\n")
    (out / "Coop.cmd").write_text(environnement + r"""if "%BNW_CONTROLE_40%"=="1" goto essai
start "" /min "%NODE%" "%PROJET%\outils\synchro.cjs" --duo "%GODOT%" "%PROJET%"
exit /b
:essai
if not defined BNW_MESURES exit /b 2
"%NODE%" "%PROJET%\outils\synchro.cjs" --duo "%GODOT%" "%PROJET%"
exit /b %errorlevel%
""", encoding="ascii", newline="\r\n")
    (out / "Couronnes.cmd").write_text((out / "Coop.cmd").read_text(encoding="ascii").replace("--duo", "--couronnes"), encoding="ascii", newline="\r\n")
    (out / "Reseau.cmd").write_text(environnement + r"""chcp 65001 >nul
"%NODE%" "%PROJET%\outils\passerelle.cjs"
exit /b %errorlevel%
""", encoding="ascii", newline="\r\n")
    shutil.copyfile(src / "JOUER.txt", out / "Lisez-moi.txt")
    contenu = {p.relative_to(out).as_posix():hashlib.sha256(p.read_bytes()).hexdigest()
               for p in sorted(out.rglob("*")) if p.is_file()}
    (out / "empreintes.json").write_text(json.dumps(contenu, indent=2),encoding="utf8")
    print(len(contenu), "fichiers vérifiés et assemblés")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for param in ["monde", "godot", "node", "modules", "chromium", "licences", "destination"]:
        parser.add_argument("--"+param, type=Path, required=True)
    creer(parser.parse_args())
