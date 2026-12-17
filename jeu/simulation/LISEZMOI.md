# Simulation

Règles pures de la partie, sans nœud de scène ni interface. Elles tournent sans affichage.

- `monde.gd` : l'état complet (`vers_dict()` et `charger()`). Seules les commandes le changent.
- `partie.gd` : la partie qui fait foi. `soumettre(commande)` met un ordre en file ou le refuse (périmé, inconnu) ; `pas()` applique les ordres du pas courant puis avance d'un pas. Un journal garde chaque ordre traité et son refus éventuel.
- `horloge.gd` : temps réel avec pause et cinq vitesses ; convertit les secondes réelles en pas fixes (24 pas par jour de jeu).
- `hasard.gd` : seul hasard autorisé dans les règles, à graine, sauvegardé avec la partie.
- `sauvegarde.gd` : la partie complète en JSON lisible, avec numéro de schéma.

Les ordres sont dans [commandes](../commandes/) : `commande.gd` (données sérialisables), `registre.gd` (liste des types, fichier tenu par l'intégration) et un script par type avec `refus()` et `executer()`.

Règles d’or : même graine et mêmes commandes donnent le même état ; l’état ne contient que des entiers et des textes ; le joueur d’un ordre est fixé par la partie, jamais par l’émetteur. Les tests `tests/test_simulation.gd` le vérifient, ainsi que la reprise exacte après sauvegarde.
