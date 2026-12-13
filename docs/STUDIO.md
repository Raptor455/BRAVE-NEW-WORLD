# Organisation du studio BRAVE NEW WORLD

## État de départ vérifié — 12 décembre 2026
La branche main affiche v233. [V233-EXPERIMENTALE.md](V233-EXPERIMENTALE.md) décrit une planche nord, des communautés, un galion projeté sur Canvas et une simplification du rendu des formations. Ces éléments doivent être vérifiés dans le jeu avant de conclure qu'ils fonctionnent. Une PR #12 sur les batailles existe déjà ; ne pas l'écraser. Les branches codex/nuit-v233 et codex/atlas-1607 existent également : leur existence ne confirme pas qu'une tâche est en cours.

## Direction
Priorité : une campagne 1607 lisible, vivante et historiquement crédible, avec une carte droite (nord en haut, proportions visuelles éventuellement adaptées), une colonisation progressive et des batailles tactiques en formations carrées.

## Lots autonomes
| Lot | Branche | Périmètre initial | Livraison |
| --- | --- | --- | --- |
| Carte | studio/carte | Projection d'affichage, atlas, relief et lisibilité | Prototype nord en haut ; coordonnées, trajets et échelles vérifiés |
| Colonisation | studio/colonisation | Communautés, exploration, relations et développement | Cycle jouable, coûts et croissance, sauvegarde et synchronisation |
| Batailles | studio/batailles | Rendu 2D des formations, sélection et informations | Carrés conservés, contrôle à plusieurs zooms ; coordination PR #12 |
| Graphismes | studio/graphismes | Villes, ports, navires et animations | Actifs originaux, prototype de rendu, provenance et budget de performance |
| Qualité | studio/qualite | Tests, mesures, documentation et rapport illustré | Rapport vérifiable, captures en jeu et contrôles automatisés |

Les branches sont des espaces de travail, pas des agents actifs. Chaque lot doit être lancé en tant que tâche Codex distincte, en indiquant explicitement la branche et le ticket correspondant. Ne pas supposer que Codex a démarré parce qu'une branche ou un ticket existe.

## Priorité de refonte 1607

La [refonte graphique et historique](REFONTE-1607.md) est désormais la priorité de production : carte #14, provinces #20 et identité #24, puis bataille #16, animations #17, sièges #21, chargements #22 et atelier #23. Conserver les tickets qualité #18 et Windows #19 comme contrôles transversaux. Les missions précédentes de colonisation restent ouvertes, sans bloquer les prototypes indépendants.

## Feuille de route active

Les tickets GitHub sont la référence pour l'état des tâches. Un ticket ouvert ne signifie pas qu'un agent travaille dessus.

| Priorité | Mission | Ticket | Branche |
| --- | --- | --- | --- |
| P0 | Établir la référence de qualité v233 | #18 | studio/qualite |
| P1 | Carte 1607 et atlas | #14 | studio/carte |
| P1 | Colonisation | #15 | studio/colonisation |
| P1 | Installation Windows et mises à jour | #19 | studio/publication |
| P2 | Batailles et coordination avec #12 | #16 | studio/batailles |
| P2 | Graphismes | #17 | studio/graphismes |

Architecture et IA : responsabilités transversales au départ ; créer des lots dédiés après le bilan #18 et l'identification de périmètres indépendants. Éviter les réécritures concurrentes.

## Démarrage d'une tâche Codex
Dans un environnement Codex autorisé sur ce dépôt, lancer une tâche séparée par ticket. Instruction type : « Lire AGENTS.md et docs/STUDIO.md, prendre le ticket #NUMERO et la branche indiquée. Synchroniser avec main sans écraser les changements existants. Réaliser un premier incrément testable, exécuter les contrôles pertinents et ouvrir une PR en brouillon. Ne pas fusionner ni publier. » Commencer par #18 ; les audits de #14, #15 et #19 peuvent se dérouler en parallèle si les périmètres ne se chevauchent pas. Les branches ne sont pas des processus actifs.

## Publication Windows
Depuis la PR #35, .github/workflows/installeur.yml publie une pré-version d'essai après le contrôle réussi d’un push interne sur main : elle n'est pas « Latest » et n'est pas proposée en mise à jour automatique. La version stable ne sort que sur déclenchement manuel (Actions → « Installeur Windows » → Run workflow sur main, case « Version stable »). Voir [le contrôle de distribution](DIAGNOSTIC-1607.md). Ne modifier VERSION.txt qu'après validation des contrôles du jeu et décision de publication. La configuration Electron prévoit une mise à jour automatique ; #19 doit la vérifier sur Windows. Ne pas confondre la présence d'un installeur en Release et un essai réussi sur une machine Windows.

## Coordination
1. Examiner les travaux existants et définir les fichiers à toucher avant d'écrire. Les agents signalent les chevauchements ; carte/colonisation/graphismes partagent parfois le rendu ou l'état de campagne.
2. Commencer par un petit incrément testable sur chaque lot. Ouvrir une PR en brouillon vers main ; ne pas fusionner automatiquement.
3. Intégrer les sources par petits lots, régénérer les HTML après chaque intégration, relancer les contrôles. La carte et la colonisation sont prioritaires ; les changements visuels de bataille sont coordonnés avec la PR #12.
4. Le directeur valide les captures, la jouabilité, les compromis de projection et la direction artistique avant intégration.
5. Après fusion d'un lot, synchroniser les autres branches avec main avant de poursuivre.

## Critères de validation transverses
- Campagne 1607 : lancement, déplacements terrestres et maritimes, sélection, sauvegarde/reprise.
- Colonisation : reconnaissance, relations avec les peuples locaux, cession ou conflit, fondation, croissance, fortification, économie ; pas de duplication après chargement ; multijoueur cohérent.
- Batailles : formations carrées, lisibilité, sélection et ordres, résultats remontant à la campagne.
- Visuel : captures avant/après à zoom comparable ; stabilité du framerate mesurée, sans conclusion basée sur un environnement différent.
- Rapport : changements effectués et raisons, limites, tests passés/échoués/non lancés, captures réelles, liens vers PR et prochaine décision.

## Configuration Codex
Utiliser un environnement cloud autorisé sur Raptor455/BRAVE-NEW-WORLD. Lire le workflow de contrôle pour préparer Python 3, Node 22 et Chromium via Playwright. Ne pas ajouter de secrets ni activer de service facturé sans accord. Les dépendances peuvent nécessiter un accès réseau au moment de la préparation.
