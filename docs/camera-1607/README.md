# V30.4 · Suivre une armée sous la pluie

Campagne de 1607, France, 1er mars. Sully reçoit l’ordre de marcher de Paris à Rouen. Le test fixe le ciel à 9 h et place un orage sur Paris dans un profil isolé. Les six images proviennent directement de la carte du jeu, sans les menus. La météo des parties normales suit toujours la simulation.

## Déplacer la carte sans perdre la colonne

Les deux vues montrent le même instant, pendant que le bouton central est encore enfoncé. La souris a parcouru 108 pixels vers la droite et 36 vers le bas. Le centre de Paris se retrouve en (908, 486) sur une carte de 1 600 × 900 pixels, au même grossissement.

### V30.3 pendant le déplacement

![Ancienne vue en déplacement](V304-GlissementAvant.jpg)

### V30.4 pendant le déplacement

![Colonne, ordre de marche et pluie pendant le même déplacement](V304-GlissementApres.jpg)

Le dessin simplifié faisait disparaître la colonne, la pluie, le tracé et la garnison. Le jeu conserve maintenant les couches de la vue active, y compris le brouillard de guerre. On peut suivre la sortie de Paris, repérer les hommes restés sur place et vérifier la direction de la colonne sans relâcher la molette. Les règles de visibilité, les trajets et les sauvegardes restent inchangés.

Sur le déplacement, son retour et un aller-retour de zoom, la colonne et la météo manquaient sur 66 des 85 images contrôlées en V30.3. En V30.4 elles restent présentes sur les 88 images vérifiées, dont 54 obtenues par recadrage. Le contrôle suit les fonctions de dessin et la source des images recadrées. Il vérifie aussi la présence de la garnison, la sélection de la colonne aux points photographiés et l’absence de calcul de nouvelle tuile pendant ces gestes.

## Zoom et dézoom

Le premier déplacement de la caméra est progressif. Pour un cran simulé de 120 unités vers l’avant à 60 pas par seconde, la première image grossit de 1,6 % au lieu de 5,8 %. La hausse maximale par pas est de 3,6 %. Ces chiffres décrivent la courbe de la caméra et ne mesurent pas le débit du jeu.

Le zoom reprend le dernier dessin disponible et le dézoom prévoit une marge autour du pointeur. Le moteur recalcule la position des zones cliquables. Quand le temps avance, la réutilisation est bornée à 90 ms et à un centième de jour de jeu. À la frontière entre deux échelles, le moteur adapte le dessin à la nouvelle vue. Les tuiles gardées en mémoire couvrent les zones en attente et les détails apparaissent par fondu. Les calculs de relief en arrière-plan utilisent désormais la résolution des tuiles finales, même si la projection est réduite.

### Au repos, V30.3 puis V30.4

![Paris avant, au repos](V304-ReposAvant.jpg)

![Paris après, au repos](V304-ReposApres.jpg)

### Pendant le zoom, V30.3 puis V30.4

Première image au-delà du seuil de 69, centrée sur Paris. La courbe change, donc les échelles instantanées diffèrent légèrement (70,6 et 69,8).

![Zoom avant la mise à jour](V304-ZoomAvant.jpg)

![Zoom après la mise à jour](V304-ZoomApres.jpg)

## Six crans autour de Paris

Sur le cadre de 1 600 × 900 pixels, le test enchaîne trois allers-retours de molette, un cran à la fois. Le pointage reste à moins d’un pixel de Paris. Les intervalles médians entre images sont de 16,7 ms pour les deux versions. Le plus long intervalle est de 16,8 ms dans les deux cas sur ce passage. La V30.4 étale les changements de grossissement sur 114 images au total contre 108. La capture JPEG est désactivée pendant ce chronométrage. Lors d’un [autre passage sur le même code](https://github.com/Raptor455/BRAVE-NEW-WORLD/actions/runs/49310319554/job/151726072339), la médiane reste à 16,7 ms mais une image atteint 49,9 ms.

## Mesures des grands changements d’échelle

Les deux versions tournent successivement dans Chromium sur la même machine de test distante en 1 920 × 1 080. La série part de la France à 0,38. Le pic pendant le geste donne le plus long intervalle entre deux images de la molette. Le 95e centile inclut aussi les douze images de stabilisation. Les nombres sont en millisecondes. Plus ils sont petits, mieux c’est.

| Échelle visée | Temps | Pic du geste V30.3 | Pic du geste V30.4 | 95e centile V30.3 | 95e centile V30.4 |
|---|---|---:|---:|---:|---:|
| 120 | Pause | 33 | 52 | 40,9 | 44,8 |
| 0,24 | Pause | 28 | 55 | 27,4 | 44,4 |
| 12 | En marche | 43 | 56 | 88,3 | 55,5 |
| 120 | En marche | 26 | 61 | 30,1 | 40,7 |
| 1,1 | Pause | 35 | 53 | 25,2 | 37,9 |
| 55 | Pause | 23 | 50 | 23,1 | 36,3 |

Sur ces six parcours, le pic pendant la molette passe de 43 à 61 ms. Le temps cumulé consacré au calcul direct du relief sur le fil principal passe de 149 à 0 ms pendant ces fenêtres. Ce dernier relevé exclut le travail en arrière-plan et la suite de la mise au point.

Les pics du geste sont plus élevés sur les six grands changements d’échelle. Conserver les hommes et le ciel coûte encore du temps lors des nouveaux dessins. Sur le trajet vers la vue Terrain à vitesse 1, l’intervalle maximal en incluant les douze images de stabilisation baisse de 125 à 83 ms. Sur la première arrivée au zoom maximal en pause, il augmente de 91 à 103 ms. Le détail complet y apparaît environ deux secondes après cette fenêtre dans les deux versions.

## Essai en partie

1. Choisir la France, garder la pause et ordonner à Sully de rejoindre Rouen depuis Paris.
2. Dans la vue Terrain, maintenir le bouton central et suivre le tracé. Observer la garnison et les effets du ciel si la météo s’y prête.
3. Garder le pointeur sur Paris, tourner la molette dans les deux sens puis recommencer à vitesse 1. Vérifier le point visé et la sélection de la colonne.

## Limites

La carte peut rester moins nette pendant un geste rapide. Les ombres fines, les cultures et certaines textures se précisent encore après l’arrêt, en particulier sur une zone visitée pour la première fois. Les trois niveaux de lecture conservent leurs propres symboles. Les mesures dépendent du matériel et du contenu de la partie. Elles ne garantissent pas la même cadence sur le PC du joueur.

[Comparaison sur la même machine](https://github.com/Raptor455/BRAVE-NEW-WORLD/actions/runs/49310319554/job/151726071779) · [Code testé](https://github.com/Raptor455/BRAVE-NEW-WORLD/tree/f2abb1cc533e20ce695a80ab7948b8fdffe5630b) · [Scénario de contrôle](../../outils/controle/camera.js)
