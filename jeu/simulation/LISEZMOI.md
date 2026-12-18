# Simulation

Règles pures de la partie, sans nœud de scène ni interface. Elles tournent sans affichage.

- `monde.gd` : l'état complet (`vers_dict()` et `charger()`). Seules les commandes le changent. Chaque domaine (vague 2 : `temps`, `carte`, `troupes`, `marche`, `ravitaillement`, `economie`, `compagnie`, `bataille` ; vague 3 : `diplomatie`, `ia`, `mer`, `lignes`, `commerce`, `couronne`, `camp`, `colonisation`, `nations`, `sieges` ; AF-10 : `exploration` ; puis `buts`) a son script `simulation/<domaine>.gd` avec `preparer(monde)` et `pas(monde)`, et range son état dans `monde.etat[domaine]`. `Monde.DOMAINES` fixe l'ordre des domaines à chaque pas.
- `partie.gd` : la partie qui fait foi. `soumettre(commande)` met un ordre en file ou le refuse (périmé, inconnu) ; `pas()` applique les ordres du pas courant puis avance d'un pas. Un journal garde chaque ordre traité et son refus éventuel.
- `horloge.gd` : temps réel avec pause et trois vitesses (×1, ×4, ×10) ; convertit les secondes réelles en pas fixes (64 pas par jour de jeu, valeurs tenues par `temps.gd`).
- `hasard.gd` : seul hasard autorisé dans les règles, à graine, sauvegardé avec la partie.
- `sauvegarde.gd` : la partie complète en JSON typé (`JSON.from_native`), avec numéro de schéma : entiers, ordre des clés et réels au bit près (écrits par leurs 64 bits sous la clé réservée `reel64`) sont gardés. Pas de `Vector2` ni d’objet dans l’état. Au rechargement, chaque domaine qui déclare `verifier_donnees(monde)` peut refuser la sauvegarde.

Les ordres sont dans [commandes](../commandes/) : `commande.gd` (données sérialisables), `registre.gd` (fichier tenu par l'intégration), un fichier `commandes/<domaine>.gd` par domaine qui déclare ses types (chaque chantier n'édite que le sien) et un script par type avec `refus()` et `executer()`.

Règles d’or : même graine et mêmes commandes donnent le même état ; le joueur d’un ordre est fixé par la partie, jamais par l’émetteur. Les tests `tests/test_simulation.gd` le vérifient, ainsi que la reprise exacte après sauvegarde.

## Entités partagées entre domaines

Une armée, une compagnie ou une ville est désignée par un identifiant stable (`monde.nouvel_id("a")` pour une armée). Chaque domaine range ses propres données sous cet identifiant dans son état : la position et l'itinéraire dans `etat.marche`, les régiments et le moral dans `etat.troupes`, les vivres dans `etat.ravitaillement`, la caisse dans `etat.economie`. Un domaine lit l'état d'un autre par les fonctions statiques de son script, jamais en écrivant dans son dictionnaire.

## Fichiers tenus par l'intégration

`monde.gd`, `partie.gd`, `sauvegarde.gd`, `commandes/registre.gd`, `project.godot` et ce fichier. Un chantier qui a besoin d'un changement le demande dans sa PR.

## Écrans

Chaque écran est une scène à part, `affichage/ecrans/<nom>.tscn`, tenue par son chantier. La barre de boutons de la scène de partie ouvre `res://affichage/ecrans/<nom>.tscn` quand le fichier existe : ajouter un écran ne demande aucune modification de la barre. Un écran lit l'état et envoie des commandes ; il n'écrit jamais l'état.
