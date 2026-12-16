---
name: capture-en-jeu
description: Prendre une capture du jeu Godot sans écran pour montrer un rendu à Baptiste. Obligatoire pour toute proposition visuelle (carte, interface, armées).
---

Baptiste veut voir chaque changement visuel rendu en jeu, jamais seulement décrit.

1. Données de la carte : si `prototypes/campagne31/donnees/` est absent, lancer `bash outils/claude/donnees-godot.sh` (récupère les données faites par la CI sur main). Sans elles, l'écran affiche « La carte de 1607 manque à cette copie ».
2. Capture :
   `xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --path prototypes/campagne31 --resolution 1600x900 -s res://tests/capture.gd -- --sortie=/tmp/bnw/<nom>.png --attente=15`
   Options : `--scene=res://<scene>.tscn` pour un autre écran. Sans `BNW_NODE` (chemin de node), le jeu démarre en mode atlas, sans les règles.
3. Faire vérifier l'image par l'agent `verificateur-rendu`, avec ce qui était demandé. Ne pas conclure sur la seule absence d'erreur.
4. Faire une capture avant et une après quand on change un écran existant.
5. Joindre les captures à la PR ou au message pour Baptiste. Elles ne vont jamais dans le dépôt.

Sur GitHub, le flux `Godot` refait une capture de départ à chaque PR (artefact `captures-godot`).
