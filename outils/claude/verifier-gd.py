"""Vérifie la syntaxe d'un script GDScript juste après sa modification (hook PostToolUse).

Lance `godot --headless --check-only` sur le fichier .gd modifié. En cas d'erreur, renvoie
le message à Claude (code 2) pour qu'il corrige tout de suite. Sans Godot, ne fait rien.
"""
import json
import os
import shutil
import subprocess
import sys


def projet(chemin):
    d = os.path.dirname(os.path.abspath(chemin))
    while d != os.path.dirname(d):
        if os.path.isfile(os.path.join(d, "project.godot")):
            return d
        d = os.path.dirname(d)
    return None


def main():
    donnees = json.load(sys.stdin)
    chemin = (donnees.get("tool_input") or {}).get("file_path", "")
    if not chemin.endswith(".gd") or not os.path.isfile(chemin):
        return
    godot = os.environ.get("GODOT") or shutil.which("godot") or os.path.expanduser("~/.local/bin/godot")
    racine = projet(chemin)
    if not racine or not os.path.isfile(godot):
        return
    res = "res://" + os.path.relpath(os.path.abspath(chemin), racine).replace(os.sep, "/")
    r = subprocess.run([godot, "--headless", "--path", racine, "--check-only", "--script", res],
                       capture_output=True, text=True, timeout=80)
    if r.returncode != 0:
        lignes = [l for l in (r.stdout + r.stderr).splitlines() if "ERROR" in l or "at:" in l]
        print(f"Erreur de syntaxe GDScript dans {res} :\n" + "\n".join(lignes[:12]), file=sys.stderr)
        sys.exit(2)


if __name__ == "__main__":
    try:
        main()
    except SystemExit:
        raise
    except Exception:
        sys.exit(0)
