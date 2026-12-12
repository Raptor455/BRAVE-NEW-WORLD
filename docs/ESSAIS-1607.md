# Campagne 1607 • Essais du 12 décembre 2026

Branche de travail basée sur 77587ffe, PR #25. Conserver en brouillon. Ne pas installer comme mise à jour de v233. Les blocs de bataille demandent une revue croisée avec #12 avant toute fusion.

## Comparaison en jeu

France, 1er mars, partie en pause. Alpes, 8,4° E et 46° N, zoom 3, Chromium 131 en rendu logiciel à 1 600 × 900. La caméra utilise les longitudes et latitudes pour l’affichage. La projection de simulation et les distances d’origine sont conservées. Les images montrent le chargement progressif des tuiles.

| Avant | Nord en haut |
|---|---|
| ![Alpes avant](essais-1607/avant1607alpes.jpg) | ![Alpes après](essais-1607/apres1607alpes.jpg) |

Mesure indicative sur la France en pause à 1° E et 47° N, zoom 1,1. Après 4,7 secondes et une capture, différences entre 60 rappels requestAnimationFrame, médiane basse et 57e valeur triée. Base 33,3 / 83,3 ms, refonte 83,4 / 116,6 ms. Les autres charges variaient. Le coût du rendu nord en haut doit être mesuré sur Windows avec accélération avant publication. Pour isoler la projection, ouvrir aussi `?projection=laea`. Un essai de découpe des rectangles source sans gain démontré a été retiré.

## Vérifications effectuées au cours du développement

- `python3 outils/assembler.py` puis `python3 outils/assembler.py --verifier`. Pages conformes. `git diff --check HEAD` sans erreur.
- Avec Node 24, `node outils/controle/communautes.js`, `exploration.js`, `atelier1607.js` et `juridictions.js` au même emplacement. Hiver, commerce et aide en solo, reprise des 735 lignes de découverte, 144 modèles de 13 types, géométrie de 26 croquis.
- Copie de travail du contrôle Playwright du dépôt, adaptée aux ressources locales, aux délais du rendu logiciel et à Chromium 131 sous Linux. Les sélections `seul=1607,lieux,nations,commerce`, `seul=colonie`, `seul=bataille`, `seul=naval`, `seul=deux` ont réussi. Tests communs répétés, ne pas additionner leurs compteurs. Cinq départs de 60 jours, 312 lieux, 33 nations, deux villages et un fort, promotion avec population augmentée pour le test, reprise de sauvegarde et un an de commerce. Le contrôle naval simule un retour avec les cinq catégories de navires de 1607.
- Deux onglets en transport local synchronisés au jour 6,16 sur le scénario de compatibilité puis au jour 4,78 avec `?mplocal&carte=monde`. Aucun test réseau distant.
- Navigation dans le conseil, projet de traité, ordre de navigation en 11 étapes depuis Brest, contrôle du registre colonial après reprise. Exercice de [Palmanova](SIEGES-1607.md) ouvert et lancé. Les essais ne couvrent pas un siège entier.
- `python3 installeur/preparer_jeu.py . ../vendor ../winverif` avec dépendances locales. Pages sans lien externe résiduel selon le préparateur. Parcours de campagne dans ce paquet avec interface de test injectée, aucun centre de ville manqué par le sélecteur dans l’état testé. Aucun test natif de l’installeur ou du mécanisme de mise à jour.

## Avant intégration

Relancer la CI Node 22 et les essais sur Windows. Vérifier les limites de projection à faible zoom, les interactions avec la PR #12 et des sauvegardes réelles de longue durée. La bande orientale reste moins détaillée. Les [juridictions](JURIDICTIONS-1607.md) sont indicatives et ne remplacent pas les provinces militaires. Les communautés autonomes sont limitées au solo. Des scénarios et animations de compatibilité subsistent. Les écrans utilisent des tracés procéduraux, sans ajout de tableaux d’époque.
