# Projet Godot (base jouable)

- Après chaque modification : `godot --headless --path . -s res://tests/lancer.gd` (quelques secondes). Toute nouvelle règle arrive avec son test dans `tests/test_<domaine>.gd`.
- Règles : pas d’accès aux nœuds ni à l’interface dans le code de simulation, hasard avec graine, état sérialisable.
- Interface : compter les boutons de chaque écran, garder l’essentiel visible, détail un clic plus loin. Capture avant et après obligatoire.
- Ne pas créer de script au nom versionné. Fondre plutôt dans le script stable du sujet.
- `art_militaire/` contient des images de 20 à 30 Mo : ne pas les ouvrir, ne pas en ajouter d’autres.
- `donnees/` est généré (ignoré par Git) : voir le README, section « Reproduire une copie locale », ou l’artefact `donnees-godot` de la CI.
