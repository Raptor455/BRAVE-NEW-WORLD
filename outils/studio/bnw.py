"""Studio BNW 1.0 — outils de développement et passations."""
import argparse
from pathlib import Path
import re
import sqlite3
import subprocess
import sys

from atelier import (ROOT, GAME, actifs, branche, cache, charge, git, registre,
                     reserver, terminer)
from controles import plan, NIVEAUX
from execution import besoin, environnement, executer

DOCS = """ETAT-DU-PROJET FEUILLE-DE-ROUTE ARCHITECTURE DIRECTION-ARTISTIQUE
MECANIQUES BUGS-CONNUS PROTOCOLE HISTORIQUE PUBLICATION""".split()


def version():
    return re.search('config/version="([^"]+)"',(GAME/"project.godot").read_text(encoding="utf8"))[1]


def etat():
    print("Studio BNW 1.0 | Godot",version(),"|",branche(),git("rev-parse","--short","HEAD"))
    print(git("status","--short") or "Copie propre")
    print((ROOT/"STUDIO/ETAT-DU-PROJET.md").read_text(encoding="utf8").split("##")[0].strip())
    with registre() as db:
        for row in actifs(db):
            print("Réservé", *row)
    print("Passations",git("log","-4","--format=%h %s","--","STUDIO/passations"))
    for f in sorted((ROOT/"STUDIO/passations").glob("*.md")):
        print(f.name)
    rapports = sorted((ROOT/".bnw-studio/rapports").glob("*/rapport.json"))
    if rapports:
        print("Dernier rapport local",rapports[-1])


def audit():
    for f in [ROOT/"AGENTS.md",ROOT/".agents/skills/bnw-studio/SKILL.md",
              *(ROOT/f"STUDIO/{nom}.md" for nom in DOCS)]:
        texte = f.read_text(encoding="utf8")
        if not texte.strip():
            raise ValueError(f"Document vide {f}")
        for lien in re.findall(r"\]\(([^)]+)\)",texte):
            if not lien.startswith(("https://","http://","#")) and not (f.parent/lien.split("#")[0]).exists():
                raise ValueError(f"Lien absent {f.name} {lien}")
    paquet = (ROOT/"installeur/paquet-godot.py").read_text(encoding="utf8")
    if f'VERSION = "{version()}"' not in paquet:
        raise ValueError("Versions du paquet et de Godot différentes")
    for cmd in plan([], "complet"):
        if cmd[0] == "godot-test" and not (GAME/f"outils/{cmd[1]}.gd").exists():
            raise ValueError(cmd)
        for x in cmd[1:]:
            if x.endswith((".cjs",".js",".py")) and not (ROOT/x).is_file():
                raise ValueError(x)
    print("Documents, liens locaux, scripts et version du paquet vérifiés",version())


def changements(base):
    fichiers = set()
    if not base:
        for ref in ["origin/main","main"]:
            if subprocess.run(["git","rev-parse","--verify","--quiet",ref],cwd=ROOT,stdout=subprocess.DEVNULL).returncode == 0:
                base = ref
                break
    if base:
        base = git("merge-base","HEAD",base)
    for sortie in [git("diff","--name-only","--no-renames","-z",base or "HEAD","--"),
                   git("ls-files","--others","--exclude-standard","-z")]:
        fichiers.update(filter(None,sortie.split("\0")))
    return sorted(fichiers)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action",required=True)
    sub.add_parser("etat")
    p = sub.add_parser("reserver")
    p.add_argument("nom")
    p.add_argument("chemins",nargs="+")
    sub.add_parser("liberer").add_argument("nom")
    p = sub.add_parser("fin")
    p.add_argument("nom")
    for champ in ("fait","reste","decision","tests","limite","suite"):
        p.add_argument("--"+champ,required=True)
    for nom in ("dev","audit","release","test","capture","balance","build"):
        p = sub.add_parser(nom,aliases=["bnw-"+nom])
        if nom == "dev":
            p.add_argument("--cache",choices=["sauver","restaurer"])
        if nom in ("test","capture","balance","build"):
            p.add_argument("--plan",action="store_true")
        if nom == "test":
            p.add_argument("niveau",nargs="?",default="rapide",choices=NIVEAUX)
            p.add_argument("--base")
            p.add_argument("--fichiers",nargs="+")
        if nom == "capture":
            p.add_argument("--avant",type=Path)
        if nom == "balance":
            p.add_argument("--pays",default="fra",choices="fra esp ang hol por".split())
            p.add_argument("--ans",type=int,default=1)
            p.add_argument("--pas",type=int,default=1,choices=[1,2,4,8,16,32,64])
            p.add_argument("--temoin",action="store_true")
    a = parser.parse_args()
    a.action = a.action.removeprefix("bnw-")
    if a.action == "etat":
        etat()
    elif a.action == "reserver":
        reserver(a.nom,a.chemins)
    elif a.action in ("liberer","fin"):
        terminer(a)
    elif a.action == "dev":
        env = environnement()
        for k in ("GODOT","BNW_NODE","BNW_MONDE","NODE_PATH","PLAYWRIGHT_BROWSERS_PATH","CONTROLE_LIB"):
            print(k,env.get(k,"à configurer"))
        besoin(env,"BNW_MONDE")
        if a.cache:
            with charge():
                cache(Path(env["BNW_MONDE"]),a.cache)
        besoin(env,"GODOT","BNW_NODE","NODE_PATH","PLAYWRIGHT_BROWSERS_PATH")
        for fichier in (Path(env["NODE_PATH"])/"playwright/package.json",GAME/"donnees/reperes.json",
                        Path(env["BNW_MONDE"])/"empreintes.json"):
            if not fichier.is_file():
                raise ValueError(f"Prérequis absent {fichier}")
    elif a.action == "audit":
        audit()
    elif a.action == "release":
        audit()
        print("Préparation locale uniquement",branche(),git("rev-parse","HEAD"))
        if git("status","--porcelain"):
            raise ValueError("Copie modifiée")
        print("Lire STUDIO/PUBLICATION.md et vérifier la CI, le canal et l’accord de publication.")
    elif a.action == "test":
        fichiers = a.fichiers or changements(a.base)
        print(len(fichiers),"fichiers concernés")
        executer(plan(fichiers,a.niveau),a)
    elif a.action == "capture":
        executer([["godot-test","essai_110"]],a)
    elif a.action == "balance":
        if not 1 <= a.ans <= 106:
            parser.error("Durée entre 1 et 106 ans")
        cmd = ["node","prototypes/campagne31/outils/valider-equilibre105.cjs",
               a.pays,str(a.ans),str(a.pas)]
        executer([cmd+ (["--temoin"] if a.temoin else [])],a)
    elif a.action == "build":
        executer([["portable"]],a)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, KeyError, sqlite3.Error, subprocess.SubprocessError) as exc:
        sys.exit(f"Studio interrompu · {exc}")
