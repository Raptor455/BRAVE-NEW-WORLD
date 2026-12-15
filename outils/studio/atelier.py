"""Mémoire locale et cache communs aux worktrees Git."""
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import sqlite3
import subprocess
import tempfile
from contextlib import contextmanager
from datetime import datetime, timezone

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "prototypes/campagne31"


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, encoding="utf8").rstrip("\n")


def branche():
    return git("branch", "--show-current") or "detache-" + git("rev-parse", "--short", "HEAD")


def commun():
    depot = Path(git("rev-parse", "--path-format=absolute", "--git-common-dir")).parent
    return depot / ".bnw-studio"


def maintenant():
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def normaliser(chemin):
    p = PurePosixPath(chemin.replace("\\", "/").casefold())
    if not p.parts or p.is_absolute() or ".." in p.parts or re.search(r'[:*?<>"|\x00-\x1f]', chemin):
        raise ValueError("Chemin relatif explicite requis")
    return str(p)


def conflit(a, b):
    return (a+"/").startswith(b+"/") or (b+"/").startswith(a+"/")


@contextmanager
def registre():
    dossier = commun()
    dossier.mkdir(exist_ok=True)
    db = sqlite3.connect(dossier/"fils.sqlite")
    try:
        with db:
            db.execute("BEGIN IMMEDIATE")
            db.execute("CREATE TABLE IF NOT EXISTS fils (nom TEXT PRIMARY KEY, branche TEXT, dossier TEXT, debut TEXT, chemins TEXT)")
            yield db
    finally:
        db.close()


def actifs(db):
    return db.execute("SELECT nom, branche, debut, chemins FROM fils ORDER BY debut").fetchall()


def reserver(nom, chemins):
    if not re.fullmatch("[a-z0-9][a-z0-9-]{0,63}", nom):
        raise ValueError("Nom court en minuscules, chiffres et tirets")
    chemins = sorted(set(map(normaliser, chemins)))
    with registre() as db:
        for sujet, br, _, zones in actifs(db):
            if sujet == nom or any(conflit(a,b) for a in chemins for b in json.loads(zones)):
                raise ValueError(f"Déjà réservé par {sujet} ({br}) {zones}")
        db.execute("INSERT INTO fils VALUES (?,?,?,?,?)",
                   (nom, branche(), str(ROOT), maintenant(), json.dumps(chemins, ensure_ascii=False)))


def historique_local(debut, br):
    lignes = []
    for p in sorted((ROOT/".bnw-studio/rapports").glob("*/rapport.json")):
        try:
            r = lire(p)
            if r["date"] < debut or r["branche"] != br:
                continue
            resultats = r["resultats"]
            ok = sum(x["succes"] is True for x in resultats)
            total = sum(x["secondes"] for x in resultats)
            lignes.append(f"- {r['date']} · {r['head'][:8]} · {ok} réussis sur {len(resultats)} enregistrés · {total:.1f} s")
        except (OSError, KeyError, ValueError, TypeError):
            continue
    return lignes


def terminer(a):
    with registre() as db:
        row = db.execute("SELECT chemins, debut FROM fils WHERE nom=? AND branche=? AND dossier=?",
                         (a.nom, branche(), str(ROOT))).fetchone()
        if not row:
            raise ValueError("Réservation absente de cette branche et de cette copie")
        if a.action == "fin":
            sortie = ROOT/"STUDIO/passations"/(a.nom+".md")
            sortie.parent.mkdir(parents=True, exist_ok=True)
            contenu = [f"# {a.nom}", "", maintenant(), f"Branche {branche()} · HEAD {git('rev-parse','--short','HEAD')}",
                       "Périmètre réservé " + ", ".join(json.loads(row[0])),
                       "État Git à la clôture (avant ajout de cette fiche)", "~~~",
                       git("status","--short") or "Propre", "~~~"]
            for champ in ["fait","reste","decision","tests","limite","suite"]:
                contenu.extend(["", "## " + champ.capitalize(), getattr(a,champ)])
            traces = historique_local(row[1], branche())
            if traces:
                contenu.extend(["", "## Exécutions locales pendant la réservation", "",
                                "Les contrôles enregistrés peuvent précéder les dernières modifications.", *traces])
            with sortie.open("x", encoding="utf8") as f:
                f.write("\n".join(contenu)+"\n")
            print(sortie)
        db.execute("DELETE FROM fils WHERE nom=?", (a.nom,))


@contextmanager
def charge():
    dossier = commun()
    dossier.mkdir(exist_ok=True)
    db = sqlite3.connect(dossier/"charge.sqlite", timeout=1)
    try:
        db.execute("BEGIN IMMEDIATE")
        yield
    finally:
        db.close()


def lire(p):
    return json.loads(p.read_text(encoding="utf8"))


def empreinte(p):
    with p.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def inventaire(d):
    return {p.relative_to(d).as_posix(): empreinte(p) for p in sorted(d.rglob("*")) if p.is_file()}


def empreinte_source(p):
    # Les copies Windows peuvent avoir des fins de ligne différentes pour le même texte.
    contenu = p.read_bytes()
    if b"\0" not in contenu:
        contenu = contenu.replace(b"\r\n", b"\n")
    return hashlib.sha256(contenu).hexdigest()


def cache(monde, mode):
    donnees = GAME/"donnees"
    manifeste = monde/"empreintes.json"
    for nom, sha in lire(manifeste).items():
        p = (monde/nom).resolve()
        if not p.is_relative_to(monde.resolve()) or empreinte(p) != sha:
            raise ValueError("Monde incohérent " + nom)
    sources = {p: empreinte_source(ROOT/p) for p in git("ls-files","-z","--","prototypes/campagne31/outils",
               "outils/carte","outils/hors-ligne.py","src").split("\0") if p}
    sources["monde"] = empreinte(manifeste)
    cle = hashlib.sha256(json.dumps(sources, sort_keys=True).encode()).hexdigest()
    cible = commun()/"cartes"/cle
    cible.parent.mkdir(parents=True, exist_ok=True)
    if mode == "sauver":
        for nom in ["monde.json","reperes.json","traces.json","foret.png","terroirs.json","provinces55.json",
                    "arbres.png","exploration.png","provinces.png","fermes.dat","pieces.png","villages.png","passages.png"]:
            if not (donnees/nom).is_file():
                raise ValueError("Carte incomplète " + nom)
        cites = lire(donnees/"reperes.json")["cites"]
        if not cites or any(not (donnees/"villes"/f"{n['i']}.png").is_file() for n in cites):
            raise ValueError("Plans absents")
        if not cible.exists():
            with tempfile.TemporaryDirectory(dir=cible.parent) as tmp:
                d = Path(tmp)/"instantane"
                shutil.copytree(donnees, d/"donnees")
                (d/"index.json").write_text(json.dumps(inventaire(d/"donnees")), encoding="utf8")
                d.rename(cible)
    index = lire(cible/"index.json")
    if inventaire(cible/"donnees") != index:
        raise ValueError("Instantané corrompu")
    if donnees.exists():
        if inventaire(donnees) != index:
            raise ValueError("Données locales différentes, conservées")
    else:
        with tempfile.TemporaryDirectory(dir=GAME) as tmp:
            extrait = Path(tmp)/"donnees"
            shutil.copytree(cible/"donnees", extrait)
            extrait.rename(donnees)
    print("Carte vérifiée", cle[:12], len(index), "fichiers")
