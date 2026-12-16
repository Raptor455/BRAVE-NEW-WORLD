# Tests rapides du projet Godot

Sans écran, sans Node ni Chromium. Durée visée : moins de 30 secondes.

```sh
godot --headless --path prototypes/campagne31 -s res://tests/lancer.gd
godot --headless --path prototypes/campagne31 -s res://tests/lancer.gd -- --seulement=calendrier
```

1. Chaque script du projet est chargé : une erreur de syntaxe fait échouer le lancement.
2. Chaque fonction `test_*` des fichiers `test_*.gd` est lancée.

Pour ajouter un test : créer `test_<domaine>.gd` qui commence par `extends "res://tests/cas.gd"`, puis écrire des fonctions `test_...` qui appellent `egal(obtenu, attendu, "message")` ou `verifier(condition, "message")`. Une règle portée de l'ancien jeu arrive toujours avec son test, comparé aux résultats de référence de l'ancien jeu.

Le premier import du projet (`godot --headless --path prototypes/campagne31 --import`) doit avoir été fait ; le démarrage des sessions cloud s'en charge.
