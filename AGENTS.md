# BRAVE NEW WORLD — consignes communes aux agents

Jeu de stratégie historique. La campagne 1607 sous Godot est la base jouable. Les sources web alimentent encore la simulation. Le directeur du jeu valide les choix majeurs.

## Studio BNW 1.0

- À chaque reprise, lancer `.\bnw.cmd etat` sous Windows ou `python3 -B outils/studio/bnw.py etat`. Lire [l’état](STUDIO/ETAT-DU-PROJET.md), le [protocole](STUDIO/PROTOCOLE.md) et les passations utiles. La compétence [.agents/skills/bnw-studio](.agents/skills/bnw-studio/SKILL.md) reprend ce parcours.
- Avant les modifications, vérifier la branche, les travaux locaux et les réservations. Utiliser une copie Git liée distincte par chantier parallèle et réserver les chemins concernés. Clore avec `fin` et inclure la fiche dans la PR. Pour une simple consultation, aucune réservation nécessaire.
- Utiliser `test rapide` puis `test lot` en fonction du périmètre. Consulter le plan avant une campagne complète. Les contrôles de livraison ci-dessous restent applicables aux domaines concernés.
- Essais en arrière-plan, profil isolé. Laisser au joueur l’ouverture de son installation. Pour tout lien de jeu local, fournir une édition hors ligne vérifiée par ouverture directe avec dépendances et carte.
- Pour chaque mise à jour jouable, bilan détaillé en français, pays, scénario, date, effets sur les choix du joueur, essai reproductible, tests et limites. Intégrer les captures réelles, à cadrage identique si comparaison pertinente, ou signaler leur indisponibilité. Distinguer les propositions et les maquettes du jeu livré.

## Principes
- Préserver la version jouable sur main, les sauvegardes et le multijoueur. Ne jamais pousser directement sur main ni fusionner sans validation.
- Partir de la branche attribuée et ouvrir une pull request en brouillon vers main, avec un périmètre explicite. Signaler tout conflit avec la PR #12 (batailles) avant de modifier les mêmes blocs.
- Lire src/LISEZMOI.md, docs/STUDIO.md et, pour l'historique de la v233, docs/V233-EXPERIMENTALE.md. Vérifier l'état réel du code : certains documents sont historiques.
- Modifier les blocs .part de src/campagne ou src/bataille, et ordre.txt si nécessaire. Régénérer index.html et bataille.html avec python3 outils/assembler.py. naval.html est indépendant.
- Ne pas modifier les pages assemblées à la main, ni effacer des modules ou changer VERSION.txt sans accord. À l'intégration, résoudre les conflits dans les sources puis régénérer les pages, pas l'inverse.
- Conserver les licences et documenter les sources des données et actifs. Ne pas intégrer de packs propriétaires, de secrets ni de données personnelles dans ce dépôt public.
- Garder l'orientation nord en haut dans l'affichage souhaité, sans modifier silencieusement les distances, la navigation ou les coordonnées utilisées par la simulation.
- Préserver le mode de bataille par petits carrés, lisible même à faible zoom. Favoriser les améliorations compatibles avec les formations existantes.

## Contrôles avant livraison
- python3 outils/assembler.py
- python3 outils/assembler.py --verifier
- node outils/controle/communautes.js si la colonisation est touchée
- Pour les tests navigateur, suivre .github/workflows/controle.yml : Node 22, Playwright 1.63.0, Chromium et NODE_PATH=outils/controle/node_modules. Lancer node outils/controle/controle.js (éventuellement seul=1607, seul=bataille, seul=an, seul=deux pour isoler une régression).
- Noter les commandes, résultats et limites ; ne jamais déclarer un test passé s'il n'a pas été exécuté.
- Pour une modification visuelle, joindre des captures réelles en jeu, avec scénario, zoom et comparaison avant/après. Fournir les mesures de performance dans les mêmes conditions si possible.
- En fin de tâche : résumé, fichiers modifiés, tests, risques, captures et prochaine étape. Pas d'engagement de travail ultérieur non exécuté.
