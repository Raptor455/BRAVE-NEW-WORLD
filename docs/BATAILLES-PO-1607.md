# Batailles du Pô et de Palmanova

Premier lot graphique sur la base V30.9. La PR #12 est déjà fusionnée. Le mode tactique en petits carrés, les ordres, les distances et les conditions de victoire restent en place. La touche J ou le viseur de la barre de caméra suit le premier régiment sélectionné. Un second appui rétablit la caméra. Un déplacement au clavier libère la caméra.

## Essais dans le navigateur

Construire les pages et l’édition autonome dans un dossier neuf avec les mêmes dépendances que l’installeur. Le contrôle utilise Playwright et des contextes isolés sans réseau.

```sh
python3 outils/assembler.py
python3 outils/assembler.py --verifier
python3 outils/hors-ligne.py DOSSIER_VENDOR DOSSIER_NEUF
node outils/controle/batailles-hors-ligne.js DOSSIER_NEUF
node outils/controle/hors-ligne.js DOSSIER_NEUF
node outils/controle/controle.js seul=bataille
node outils/controle/controle.js seul=naval
node outils/controle/decors1607.js
```

Ouvrir `Batailles.html` après extraction. Les trois exercices fonctionnent en ouverture directe.

- **Plaine du Pô**, France contre Espagne le 16 mars 1607. L’exercice reprend les régiments de `prototypes/godot1607/exercice.json` et le terrain Pô de `outils/banc/terrains.json`. La caméra commence à 275. Sélectionner les Gardes et appuyer sur J puis sur Espace. Essayer la pluie et changer l’angle. Le drapeau de l’atelier a priorité. Les traces au sol sont temporaires et dépendent des rangs observés.
- **Palmanova**, exercice fictif franco-espagnol sans date précise. Activer 2,5D puis zoomer sur une rue. Voir [l’étude de Palmanova](SIEGES-1607.md) pour les conventions du plan. Les quartiers génériques varient selon le site et la taille, avec des variantes pour la Manche, les Flandres et le Midi. L’habillage ne déplace aucune porte ni brèche.
- **Carthagène des Indes**, Angleterre contre Espagne, juin 1708. Examiner les reflets de l’eau et le mouvement des voiles. Les mouvements de la mer et des figurants restent visuels.

## Dessins et limites

Les livrées, variations individuelles et bâtiments sont des créations procédurales pour le jeu. Ils réutilisent les formes et blasons du projet. Les trois images de `outils/illustrations` proviennent de captures directes des exercices de cette branche. Les bâtiments 2,5D sont projetés sur le plan de jeu. Les régions ne représentent pas des restitutions historiques exhaustives.

Le projet plus large inclut encore la reconnaissance préalable des sites, la persistance des dégâts entre deux batailles, de nouvelles familles architecturales et la refonte détaillée des navires. Ce lot ne change ni les sauvegardes ni le protocole multijoueur. Le coût de la projection urbaine à la rotation et celui des nouveaux reflets doivent encore être mesurés sur matériel graphique réel.

## Deuxième édition « Au cœur des rangs »

Dans `Batailles.html`, le lien « Voir les cuirassiers du Pô en marche » ouvre le même exercice franco-espagnol du 16 mars 1607. Cette variante seule confie au régiment un ordre initial de déplacement rapide. Appuyer sur Espace pour voir le départ. L’entrée normale « Plaine du Pô » garde le déploiement libre.

Dans la bataille solo, sélectionner un régiment puis appuyer sur K. Sans sélection compatible, la caméra prend le régiment compatible le plus près du centre de la vue. Les commandes tactiques sont masquées le temps de l’observation. Le temps de jeu continue si la bataille était en cours. Mettre en pause avec Espace pour observer la marche sans laisser avancer le reste du front. Les flèches gauche et droite parcourent les régiments du joueur sans modifier la sélection. La molette zoome et les flèches courbes font tourner la caméra. K ou Échap rend la vue précédente. J reste disponible pour un suivi avec les commandes.

Les membres, le dos, le port de tête, les oreilles et les crins réagissent aux phases déjà simulées. Le cavalier accompagne le mouvement. Les appuis proches soulèvent des éclats de terre ou de boue. Les petites touffes suivent la position et la saison du champ. La projection reste en 2,5D. Des figurines ou une hampe peuvent se recouvrir lorsque les rangs sont serrés. Les tiges et les herbes sont décoratives. Le dessin procédural est original et les étoffes restent compatibles avec l’atelier.

Les poses rapprochées partagent jusqu’à 132 supports dans le cache de dessin. L’ombre et le reflet sont redessinés à chaque changement de pose. Une surface déjà en attente d’affichage ne peut pas être recyclée pendant la même image.

Les contrôles ci-dessus sont complétés par les scripts suivants.

```sh
node outils/controle/allures1607.js
node outils/controle/rangs1607.js
node outils/controle/orientation1607.js
node outils/controle/relief1607.js
node outils/controle/couleurs1607.js
node outils/controle/atelier1607.js
```

Les cinq comparaisons hors ligne de cette édition opposent les deux lots sur la même carte et dans le même cadrage à 1 440 × 900. Les distances sont de 60 et 92 pour les cavaliers, 67 pour les Gardes, 112 pour les tercios et 360 pour les formations. Le film reprend la vraie boucle du jeu avancée par pas de 40 ms, avec une caméra de distance 38 inclinée à 37°. Sa cadence est celle de la capture. La nouvelle caméra est réservée aux formations compatibles en solo. Aucun changement de sauvegarde ou de règle de déplacement.
