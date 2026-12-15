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
    for modele in ("*.gd", "*.tscn", "project.godot", "parcours.json"):
        for f in src.glob(modele):
            shutil.copyfile(f, projet / f.name)
    for f in src.joinpath("atlas").iterdir():
        if f.suffix in (".jpg", ".json"):
            (projet / "atlas").mkdir(exist_ok=True)
            shutil.copyfile(f, projet / "atlas" / f.name)
    (projet / "outils").mkdir()
    for nom in ["campagne.cjs", "liaison.cjs", "simulation.cjs"]:
        shutil.copyfile(src / "outils" / nom, projet / "outils" / nom)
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
    (out / "Jouer.cmd").write_text(r"""@echo off
setlocal
set "NODE_PATH="
set "NODE_OPTIONS="
set "BNW_NODE="
set "PLAYWRIGHT_BROWSERS_PATH=%~dp0Campagne\moteur\chromium"
if "%BNW_CONTROLE_31%"=="1" goto essai
start "" "%~dp0Campagne\moteur\godot.exe" --path "%~dp0Campagne"
exit /b
:essai
"%~dp0Campagne\moteur\godot.exe" --path "%~dp0Campagne" --position -30000,-30000 --resolution 1600x900 --audio-driver Dummy --single-window --log-file "%BNW_MESURES%\portable.log" -- --controle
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
