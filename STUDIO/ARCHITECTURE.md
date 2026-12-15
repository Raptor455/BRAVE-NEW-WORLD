# Architecture de la campagne 1607

**Repère Studio 1.0 · Godot V110 · `46bafff`**. Le répertoire [campagne31](../prototypes/campagne31/) a gardé le nom de la première migration. Vérifier la version et la scène de départ dans [project.godot](../prototypes/campagne31/project.godot).

## Suivre un ordre en solo

1. [campagne.gd](../prototypes/campagne31/campagne.gd) traite les entrées et le temps. [etat_major.gd](../prototypes/campagne31/etat_major.gd) dessine les commandes, les zones cliquables et les unités. Un aperçu permet de choisir ou d’annuler.
2. [liaison.gd](../prototypes/campagne31/liaison.gd) lance Node, sérialise les commandes en lignes JSON de schéma 1 et attend une réponse par commande. [liaison.cjs](../prototypes/campagne31/outils/liaison.cjs) lit le tube. Réserver la sortie standard au protocole.
3. [campagne.cjs](../prototypes/campagne31/outils/campagne.cjs) ouvre le monde local dans Chromium via Playwright. [simulation.cjs](../prototypes/campagne31/outils/simulation.cjs) installe les adaptateurs dans la campagne historique. La simulation arbitre coûts, chemins, visibilité et effets. Godot pilote les pas de temps.
4. Godot fusionne l’état reçu et actualise la carte. Les positions interpolées servent au dessin. Pour les ordres, conserver les kilomètres de simulation et la conversion de [geographie.gd](../prototypes/campagne31/geographie.gd). Un champ temporaire retiré doit être explicitement vidé dans la réponse.

## Où intervenir

| Besoin | Sources et contrôle de cohérence |
|---|---|
| Fiscalité | [comptes.gd](../prototypes/campagne31/comptes.gd) compare les hypothèses. [economie102.cjs](../prototypes/campagne31/outils/economie102.cjs) et les [contrôles des comptes](../prototypes/campagne31/outils/valider-comptes110.cjs) permettent de vérifier les règlements et la signature. |
| Formulaire F7 | Vérifier d’abord [registres.gd](../prototypes/campagne31/registres.gd) et son [adaptateur](../prototypes/campagne31/outils/registres.cjs). Certains formulaires utilisent encore le rendu Chromium. |
| Reprise et archives | [session.gd](../prototypes/campagne31/session.gd) gère le point F5 et son secours. [archives.cjs](../prototypes/campagne31/outils/archives.cjs) traite les échanges d’archives. Tester séparément ces deux parcours. |
| Deux postes | [synchro.cjs](../prototypes/campagne31/outils/synchro.cjs) gère la synchronisation. [passerelle.cjs](../prototypes/campagne31/outils/passerelle.cjs) concerne le réseau local expérimental. |
| Règle historique | Suivre le [découpage des sources](../src/LISEZMOI.md). Modifier les blocs, relancer [assembler.py](../outils/assembler.py) puis son option `--verifier`. La page navale est indépendante. |

## Reproduire un problème

Le clone seul ne contient pas toutes les données générées. Suivre « Reproduire une copie locale » dans le [guide technique](../prototypes/campagne31/README.md). Utiliser une copie de travail, des profils privés et les mêmes données pour les deux versions. Un écran en mode atlas seul peut indiquer que Node est absent. Vérifier ensuite le monde hors ligne, Chromium et les exports cartographiques.

[portable.py](../prototypes/campagne31/outils/portable.py) copie les adaptateurs selon une liste explicite. Lors d’un ajout, contrôler son inclusion et l’ouverture directe du paquet avec ses dépendances. Distinguer cette vérification d’une publication.
