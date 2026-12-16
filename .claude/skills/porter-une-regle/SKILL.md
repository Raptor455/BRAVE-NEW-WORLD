---
name: porter-une-regle
description: Recopier une règle du jeu navigateur (src/) dans Godot, avec un test qui prouve que le résultat est le même. À utiliser pour toute règle de calcul encore faite par Node via liaison.gd.
---

Le jeu navigateur est la référence figée. On ne le modifie pas, on le lit.

1. Trouver la règle : `rg -n "<mot clé>" src/` (jamais ouvrir les pages assemblées `index.html`, `bataille.html`, `naval.html`). Noter le fichier `.part` et la fonction.
2. Noter trois ou quatre cas concrets : entrées et résultat attendu. Si besoin, les obtenir en lançant la fonction avec Node sur l'ancienne version, sans rien modifier.
3. Écrire d'abord le test dans `prototypes/campagne31/tests/test_<domaine>.gd` (méthodes `test_*`, classe de base `cas.gd`). Il doit échouer.
4. Écrire la règle en GDScript dans la partie simulation : pas de nœud, pas d'affichage, pas d'accès à `liaison.gd`. Données en entrée, résultat en sortie.
5. Relancer `godot --headless --path prototypes/campagne31 -s res://tests/lancer.gd -- --seulement=<domaine>` jusqu'au vert, puis la suite complète.
6. Brancher l'appel Godot à la place de l'appel Node, en gardant l'ancien chemin derrière une seule condition tant que tout n'est pas porté.
7. Dans la PR : la règle portée, les cas testés, ce qui passe encore par Node.

Une règle par PR. Si la règle dépend d'une autre non portée, porter d'abord celle-là.
