# V30.3 · Les trois échelles de la carte

Campagne 1607, France, 1ᵉʳ mars 1607. Ces captures proviennent du jeu à 1 600 × 900, en pause, avec Paris au centre. Les deux parties ont le même tirage initial.

Faites rouler la molette au-dessus de Paris. Le libellé près des boutons de zoom indique la vue. Les coordonnées, les distances, les ordres et la sauvegarde restent communs aux trois vues.

## Politique · 0,38 pixel par km

Les couleurs indiquent le contrôle des villes dans la simulation. Les lignes de partage suivent les territoires du jeu. Les hachures marquent les changements de maître pour les villes dont le propriétaire initial est renseigné. La couche « 1607 » reste disponible pour les juridictions historiques. Les étoiles indiquent les capitales des grandes puissances. Le joueur peut sélectionner les armées de campagne abritées en ville et comparer plusieurs fronts sans la multitude des petits postes.

![Europe en V30.2](V303-EuropeAvant.jpg)
![Europe en V30.3](V303-EuropeApres.jpg)

## Stratégie · 1,8 pixel par km

On peut choisir un axe de marche vers Rouen ou vers Amiens en suivant les routes, les passages sur les fleuves et les ports. Les grands axes ressortent davantage que les dessertes locales. Les ouvrages connus, les garnisons et le commerce redeviennent lisibles à cette échelle.

![Bassin parisien en V30.2](V303-FranceAvant.jpg)
![Bassin parisien en V30.3](V303-FranceApres.jpg)

## Terrain · 120 pixels par km

Les remparts, quartiers, bois et champs apparaissent progressivement. Les colonnes en route permettent de suivre un ordre en cours. La taille réelle des villes reste fixée au sol. Les noms et les symboles restent lisibles à toutes les distances où ils apparaissent.

![Paris en V30.2](V303-ParisAvant.jpg)
![Paris en V30.3](V303-ParisApres.jpg)

## Comparaison sur le même poste de calcul

[Essai de la PR](https://github.com/Raptor455/BRAVE-NEW-WORLD/actions/runs/49296385635/job/151677048368) sur Chromium isolé sous Linux. Le comparatif confronte la [V30.2](https://github.com/Raptor455/BRAVE-NEW-WORLD/commit/25fbda7d0f940163923379fd112f588ba45b9946) à la [révision de jeu mesurée](https://github.com/Raptor455/BRAVE-NEW-WORLD/commit/92877251c701c56b732a5e1c12a5b173e1028298). Le parcours chronométré est distinct des captures. Il démarre en 1 920 × 1 080 et utilise des événements de molette. Chaque cellule donne V30.2 → V30.3 en millisecondes, une valeur plus basse est préférable.

| Trajet | Pic pendant le geste | 95ᵉ centile du trajet | Pic du trajet | Pic après le trajet |
|---|---:|---:|---:|---:|
| France vers Paris, en pause | 75 → 34 | 75,3 → 30,1 | 295,5 → 92,4 | 188 → 70 |
| Paris vers l’Europe, en pause | 46 → 41 | 47,9 → 31,6 | 83,5 → 65,4 | 63 → 33 |
| Europe vers le terrain, temps actif | 66 → 48 | 139,6 → 65,1 | 182,3 → 126,2 | 98 → 63 |
| Terrain vers Paris, temps actif | 155 → 33 | 154,1 → 33,3 | 156,6 → 70 | 54 → 75 |
| Paris vers la région, en pause | 66 → 44 | 44,4 → 27,5 | 65,7 → 91,5 | 72 → 45 |
| Retour au quartier, en pause | 57 → 24 | 28,8 → 23,2 | 57,3 → 47,5 | 132 → 45 |

Le trajet comprend les douze premières images à destination. La fenêtre suivante dure 5,6 secondes à 120 pixels par km et 1,4 seconde ailleurs. Elle suit le dessin progressif. Au premier zoom vers Paris, le terrain a fini de se charger en 2,12 s dans cette fenêtre, contre 3,45 s en V30.2. Le dessin continue pendant cette période. Le retour à la région et la première série d’inversions conservent un pic plus élevé en V30.3. Une image lente peut rester perceptible après la molette. Les résultats dépendent de la machine, du cache et du pilote graphique. Un essai à distance ne reproduit pas à lui seul le comportement de l’exécutable sur le PC du joueur.

Trois séries de 18 impulsions avec inversions ont aussi été jouées à 1 600 × 900, dont une avec le temps en marche. Intervalles maximaux en ms dans l’ordre des essais (0,62, 9 et 51 pixels par km) 43 → 49 · 60 → 55 · 78 → 55. Ces séries vont jusqu’au retour au repos. Dans ces trois essais, la V30.3 écarte la génération des tuiles et le dessin complet des décors pendant le geste. Les tests contrôlent le point visé, les clics, le maintien de la pause, le temps actif et la reprise après deux erreurs de dessin provoquées.

## Reproduire

Avec les dépendances Playwright du flux de contrôle, exécuter les commandes suivantes à la racine.

```sh
python3 outils/assembler.py
python3 outils/assembler.py --verifier
node outils/controle/controle.js seul=echelles
node outils/controle/controle.js seul=paris
node outils/controle/controle.js seul=fluidite
node outils/controle/controle.js seul=paysages
```

Les fonds utilisent les données cartographiques, les couleurs des factions et les dessins procéduraux déjà présents dans le projet. Les motifs de saison sont calculés en arrière-plan avec les mêmes fonctions graphiques. Sur les navigateurs sans OffscreenCanvas, les parcelles gardent leur teinte de base. Le niveau de détail maximal peut finir de se charger après la fin du zoom. En cas d’incident, ouvrir Partie puis Relancer la carte.
