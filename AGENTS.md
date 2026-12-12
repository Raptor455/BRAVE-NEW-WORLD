# BRAVE NEW WORLD — consignes communes aux agents

Jeu de stratégie historique jouable dans le navigateur. La campagne 1607 est la priorité de développement. Le directeur du jeu valide les choix majeurs.

## Principes
- Préserver la version jouable sur main, les sauvegardes et le multijoueur. Ne jamais pousser directement sur main ni fusionner sans validation.
- Partir de la branche attribuée et ouvrir une pull request en brouillon vers main, avec un périmètre explicite. Signaler tout conflit avec la PR #12 (batailles) avant de modifier les mêmes blocs.
- Lire src/LISEZMOI.md, V233-EXPERIMENTALE.md et docs/STUDIO.md. Vérifier l'état réel du code : certains documents sont historiques.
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

## Travail avec Claude

Consulter [la coordination du studio](docs/COORDINATION.md) avant de réserver des fichiers ou de relire une PR.
