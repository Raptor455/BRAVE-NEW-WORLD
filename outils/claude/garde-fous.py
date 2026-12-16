"""Garde-fous de Claude Code pour BRAVE NEW WORLD (hook PreToolUse).

Refuse, avec une explication que Claude lit :
- un push vers main ;
- la lecture des pages assemblées (index.html, bataille.html, naval.html) par cat, head, sed…
- la modification de ces pages ;
- un commit qui contient un fichier de plus de 1 Mo.
Code 2 = action refusée. Toute erreur interne laisse passer l'action (code 0).
"""
import json
import os
import re
import subprocess
import sys

PAGES = ("index.html", "bataille.html", "naval.html")
LIMITE = 1_000_000


def refuser(message):
    print(message, file=sys.stderr)
    sys.exit(2)


def verifier_commande(cmd, dossier):
    if re.search(r"\bgit\b[^;&|]*\bpush\b", cmd) and re.search(r"(^|[\s:/+])main(\s|$|;|&)", cmd):
        refuser("Push vers main refusé : ouvrir une PR depuis une branche.")
    lecture = r"\b(cat|head|tail|less|more|sed|awk|bat|xxd)\b[^;&|]*\b(%s)\b" % "|".join(
        re.escape(p) for p in PAGES)
    if re.search(lecture, cmd):
        refuser("Page assemblée trop grosse pour être lue (plus d'un million de tokens). "
                "Chercher avec grep dans src/ ou passer par l'agent explorateur.")
    if re.search(r"\bgit\b[^;&|]*\bcommit\b", cmd):
        r = subprocess.run(["git", "diff", "--cached", "--name-only", "-z", "--diff-filter=AM"],
                           cwd=dossier, capture_output=True, text=True, timeout=20)
        gros = []
        for nom in filter(None, r.stdout.split("\0")):
            chemin = os.path.join(dossier, nom)
            if os.path.isfile(chemin) and os.path.getsize(chemin) > LIMITE and os.path.basename(nom) not in PAGES:
                gros.append(f"{nom} ({os.path.getsize(chemin) // 1000} Ko)")
        if gros:
            refuser("Fichier de plus de 1 Mo dans le commit : " + ", ".join(gros)
                    + ". Garder l'original hors dépôt et ne committer qu'une version compressée.")


def main():
    donnees = json.load(sys.stdin)
    outil = donnees.get("tool_name", "")
    entree = donnees.get("tool_input", {}) or {}
    dossier = donnees.get("cwd") or os.getcwd()
    if outil == "Bash":
        verifier_commande(entree.get("command", ""), dossier)
    elif outil in ("Edit", "Write", "NotebookEdit"):
        chemin = entree.get("file_path") or entree.get("notebook_path") or ""
        if os.path.basename(chemin) in PAGES and os.path.dirname(os.path.abspath(chemin)) == os.path.abspath(
                os.environ.get("CLAUDE_PROJECT_DIR", dossier)):
            refuser("Page assemblée : modifier les blocs de src/ puis lancer python3 outils/assembler.py.")


if __name__ == "__main__":
    try:
        main()
    except SystemExit:
        raise
    except Exception:
        sys.exit(0)
