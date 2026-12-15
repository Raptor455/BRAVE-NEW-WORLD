"""Essai sous .verification sur un bac neuf, sans modifier les deux sources.

Par défaut, Jouer.cmd identifie la version cible sans ouvrir de fenêtre.
--essai-jeu exécute les contrôles intégrés hors écran des éditions portables.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import versions


def exiger(condition, motif):
    if not condition:
        raise AssertionError(motif)


def doit_refuser(fonction, *args):
    try:
        fonction(*args)
    except ValueError:
        return
    raise AssertionError(f"Refus attendu de {fonction.__name__}")


def empreintes(profils):
    return {p.relative_to(profils).as_posix(): versions.somme(p.read_bytes())
            for p in profils.rglob("*") if p.is_file()}


def lancer(bac, nom, signature, essai):
    """Résolution par le même fichier batch que celui du joueur."""
    if os.name != "nt":
        raise OSError("Ce contrôle du lanceur nécessite Windows")
    env = os.environ.copy()
    env["BNW_AFFICHER_VERSION"] = "1"
    cmd = [str(Path(os.environ["SystemRoot"]) / "System32" / "cmd.exe"), "/d", "/c", "Jouer.cmd"]
    options = dict(cwd=bac, env=env, stdin=subprocess.DEVNULL, capture_output=True,
                   creationflags=subprocess.CREATE_NO_WINDOW, check=True)
    r = subprocess.run(cmd, timeout=10, **options)
    exiger(r.stdout.decode("ascii").strip() == nom + " " + signature, "Mauvaise édition ciblée")
    if not essai:
        return
    # Ne démarrer que des paquets munis de leur propre mode de contrôle.
    script = (bac / "ed" / nom / "Jouer.cmd").read_text(encoding="utf8")
    essai31 = 'if "%BNW_CONTROLE_31%"=="1" goto essai' in script and "-- --controle" in script
    essai40 = ('if "%BNW_CONTROLE_40%"=="1" goto essai' in script and
               'set "TEST=controle"' in script and "-- --%TEST%" in script)
    exiger((essai31 or essai40) and "-30000,-30000" in script,
           "Ce paquet ne contient pas son contrôle graphique hors écran")
    essai.mkdir()
    del env["BNW_AFFICHER_VERSION"]
    env.update(BNW_CONTROLE_31="1", BNW_CONTROLE_40="1", BNW_TEST_COMPLET="", BNW_MESURES=str(essai))
    subprocess.run(cmd, timeout=450, **options)
    logs = list(essai.glob("*.log"))
    exiger(logs and all("SCRIPT ERROR:" not in p.read_text(encoding="utf8", errors="replace") for p in logs),
           "Journal du jeu absent ou erroné")
    exiger(any(essai.glob("*.png")), "Capture en jeu absente")


def valider(ancienne, nouvelle, bac, repetition=False, essai_jeu=False):
    bac = bac.resolve()
    if ".verification" not in bac.parent.parts or bac.exists():
        raise ValueError("Choisir un nouveau sous-dossier de .verification")
    if ancienne.samefile(nouvelle):
        raise ValueError("Deux sources différentes requises")
    suivant = "v31-bis" if repetition else "v40"
    sources = {"v31": ancienne, suivant: nouvelle}
    signatures, fichiers = {}, {}
    for nom, source in sources.items():
        contenu = (source / "empreintes.json").read_bytes()
        signatures[nom] = hashlib.sha256(contenu).hexdigest()
        manifeste = json.loads(contenu)
        fichiers[nom] = len(manifeste)
        for requis in ["Jouer.cmd", "Campagne/project.godot", "Campagne/moteur/node.exe",
                       "Campagne/moteur/godot.exe", "Campagne/moteur/monde/index.html",
                       "Campagne/moteur/monde/carte/lecteur.js"]:
            exiger(requis in manifeste, f"Composant manquant · {requis}")
    identiques = signatures["v31"] == signatures[suivant]
    exiger(identiques == repetition, "Les copies identiques nécessitent --repetition et ne valident pas V40")

    def controle(n, nom):
        exiger(versions.historique(bac)[0]["version"] == nom, "Activation incorrecte")
        lancer(bac, nom, signatures[nom], bac / f"essai-{n}" if essai_jeu else None)
        print("Contrôle", n, nom, fichiers[nom], "fichiers", flush=True)

    for nom in ["../autre", "/ailleurs", "D:/hors-bac", "v31/foo:flux", "AUX.txt", "v31//x"]:
        doit_refuser(versions.chemin, nom)
    versions.installer(bac, ancienne, "v31", signatures["v31"])
    controle(1, "v31")
    profils = bac / "profils"
    preuve = profils / "Roaming" / "lecture-temoin.json"
    with preuve.open("xb") as f:
        f.write(b'{"profil":"essai","jour":8,"pays":"fra"}')
    donnees = empreintes(profils)
    doit_refuser(versions.revenir, bac)
    doit_refuser(versions.installer, bac, nouvelle, suivant, "0" * 64)
    exiger(versions.historique(bac)[0]["version"] == "v31", "Bascule malgré un refus")
    versions.installer(bac, nouvelle, suivant, signatures[suivant])
    exiger(donnees == empreintes(profils), "Profils modifiés par le changement de version")
    controle(2, suivant)
    archives = bac / "ed" / suivant / "Archives"
    if archives.is_dir():
        with (archives / "temoin.json").open("xb") as f:
            f.write(preuve.read_bytes())
    originaux = empreintes(archives)
    avant = (bac / "Jouer.cmd").read_bytes()
    donnees = empreintes(profils)

    # Altération réversible d'une seule copie dans le bac créé ci-dessus.
    temoin = bac / "ed" / "v31" / "Jouer.cmd"
    original = temoin.read_bytes()
    try:
        temoin.write_bytes(original + b"\r\n")
        doit_refuser(versions.revenir, bac)
        exiger((bac / "Jouer.cmd").read_bytes() == avant, "Retour vers une édition altérée")
    finally:
        temoin.write_bytes(original)

    versions.revenir(bac)
    exiger(donnees == empreintes(profils), "Profils modifiés par le retour")
    exiger(originaux == empreintes(archives), "Archives modifiées par le retour")
    controle(3, "v31")
    historique = versions.historique(bac)
    exiger([(j["action"], j["version"]) for j in reversed(historique)] ==
           [("installer", "v31"), ("installer", suivant), ("retour", "v31")], "Historique incohérent")
    for nom in sources:
        versions.verifier(bac / "ed" / nom, signatures[nom])
    rapport = {"historique": historique, "fichiers": fichiers, "repetition": repetition,
               "lancements_hors_ecran": 3 if essai_jeu else 0, "profils_conserves": len(donnees),
               "archives_conservees": len(originaux), "retour_altere_refuse": True,
               "manifeste_inattendu_refuse": True}
    (bac / "validation.json").write_text(json.dumps(rapport, indent=2), encoding="utf8")
    print("Validation terminée", bac)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    for nom in ("ancienne", "nouvelle", "bac"):
        ap.add_argument("--" + nom, type=Path, required=True)
    ap.add_argument("--repetition", action="store_true")
    ap.add_argument("--essai-jeu", action="store_true")
    valider(**vars(ap.parse_args()))
