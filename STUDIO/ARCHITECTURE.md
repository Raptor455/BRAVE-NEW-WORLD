# Architecture de la campagne 1607

**Repère Studio 1.0 · Godot V110 · `46bafff`**. Le projet Godot est dans [jeu](../jeu/) (anciennement `prototypes/campagne31`). Vérifier la version et la scène de départ dans [project.godot](../jeu/project.godot).

## Suivre un ordre en solo

1. [campagne.gd](../jeu/campagne.gd) traite les entrées et le temps. [etat_major.gd](../jeu/etat_major.gd) dessine les commandes, les zones cliquables et les unités. Un aperçu permet de choisir ou d’annuler.
2. [liaison.gd](../jeu/liaison.gd) lance Node, sérialise les commandes en lignes JSON de schéma 1 et attend une réponse par commande. [liaison.cjs](../jeu/outils/liaison.cjs) lit le tube. Réserver la sortie standard au protocole.
3. [campagne.cjs](../jeu/outils/campagne.cjs) ouvre le monde local dans Chromium via Playwright. [simulation.cjs](../jeu/outils/simulation.cjs) installe les adaptateurs dans la campagne historique. La simulation arbitre coûts, chemins, visibilité et effets. Godot pilote les pas de temps.
4. Godot fusionne l’état reçu et actualise la carte. Les positions interpolées servent au dessin. Pour les ordres, conserver les kilomètres de simulation et la conversion de [geographie.gd](../jeu/geographie.gd). Un champ temporaire retiré doit être explicitement vidé dans la réponse.

## Où intervenir

| Besoin | Sources et contrôle de cohérence |
|---|---|
| Fiscalité | [comptes.gd](../jeu/comptes.gd) compare les hypothèses. [economie102.cjs](../jeu/outils/economie102.cjs) et les [contrôles des comptes](../jeu/outils/valider-comptes110.cjs) permettent de vérifier les règlements et la signature. |
| Formulaire F7 | Vérifier d’abord [registres.gd](../jeu/registres.gd) et son [adaptateur](../jeu/outils/registres.cjs). Certains formulaires utilisent encore le rendu Chromium. |
| Reprise et archives | [session.gd](../jeu/session.gd) gère le point F5 et son secours. [archives.cjs](../jeu/outils/archives.cjs) traite les échanges d’archives. Tester séparément ces deux parcours. |
| Deux postes | [synchro.cjs](../jeu/outils/synchro.cjs) gère la synchronisation. [passerelle.cjs](../jeu/outils/passerelle.cjs) concerne le réseau local expérimental. |
| Règle historique | Suivre le [découpage des sources](../src/LISEZMOI.md). Modifier les blocs, relancer [assembler.py](../outils/assembler.py) puis son option `--verifier`. La page navale est indépendante. |

## Reproduire un problème

Le clone seul ne contient pas toutes les données générées. Suivre « Reproduire une copie locale » dans le [guide technique](../jeu/README.md). Utiliser une copie de travail, des profils privés et les mêmes données pour les deux versions. Un écran en mode atlas seul peut indiquer que Node est absent. Vérifier ensuite le monde hors ligne, Chromium et les exports cartographiques.

[portable.py](../jeu/outils/portable.py) copie les adaptateurs selon une liste explicite. Lors d’un ajout, contrôler son inclusion et l’ouverture directe du paquet avec ses dépendances. Distinguer cette vérification d’une publication.
