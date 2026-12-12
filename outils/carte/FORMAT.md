# Carte Europe + Amériques : format des données

Ce fichier fixe le contrat entre les scripts de `outils/carte/` (qui fabriquent les données)
et le moteur de la campagne (qui les lit). Toute modification se fait des deux côtés.

## Projection

Azimutale équivalente de Lambert (sphère, R = 6 371,0 km), centre 40° O, 20° N.
Choix de Baptiste du 11 décembre : distances justes à ± 13 % de Londres à Mexico ;
l'Europe paraît inclinée d'environ 25°.

    l = rad(lon + 40), p = rad(lat), p0 = rad(20)
    k = sqrt(2 / (1 + sin p0 sin p + cos p0 cos p cos l))
    X = R k cos p sin l
    Y = R k (cos p0 sin p − sin p0 cos p cos l)

Coordonnées de jeu (km, x vers la droite, y vers le bas, origine en haut à gauche) :

    x = X − X0,  y = Y0 − Y      avec X0 = −6 700, Y0 = 6 600
    MW = 11 300 km, MH = 14 700 km

L'inverse (x, y → lon, lat) est la formule inverse standard de la LAEA ; le moteur
l'expose sous le nom `unprj(x,y)`.

## Fichiers

Tout est sous `carte/monde/` à la racine du dépôt (servi tel quel par GitHub Pages).
Les images sont des PNG RGBA 8 bits, alpha toujours 255 (sinon le navigateur
prémultiplie et détruit les valeurs).

### Couche d'ensemble (toujours chargée)

`carte/monde/monde.json`

    { "v":1, "proj":{...constantes ci-dessus...}, "mw":11300, "mh":14700,
      "g":6,                      // km par case de la couche d'ensemble
      "tuile":192,                // km par tuile de détail
      "tw":59, "th":77,           // nombre de tuiles en x, en y
      "tuiles":"<chaîne de tw*th caractères>",  // '0' mer, '1' terre pleine, '2' mixte (côte)
      "sources":[...]             // jeux de données et licences
    }

`carte/monde/relief6.png` : 1 884 × 2 450 px, une case = 6 km.
- R, G : altitude codée `h = R*256 + G − 11000` (m) ; la mer a sa vraie profondeur.
- B : terrain, voir « Octet de terrain ».

Copies légères pour le jeu : `relief6.webp` et `climat6.webp` (WebP sans perte, RGB, fonds au-delà de 50 m
arrondis à 10 m), fabriquées par `outils/carte/alleger.py` à relancer après `fabriquer.py`. Le jeu les charge
en priorité (4,2 Mo au lieu de 7,5) et se replie sur les PNG, qui restent la référence des outils.

`carte/monde/climat6.png` : même grille.
- R : classe Köppen-Geiger (1 à 30, codes de Beck et al. 2023), 0 en mer.
- G : part de terre dans la case (0 à 255).
- B : 0 (réservé).

`carte/monde/cotes.json` : polygones de terre simplifiés à 1 km, îles de plus de 20 km².

    { "terre": [ [x0,y0, dx,dy, dx,dy, ...], ... ],   // entiers en dixièmes de km, deltas
      "lacs":  [ {"n":"lac Ontario", "p":[...même codage...]}, ... ] }

`carte/monde/fleuves.json` : fleuves dont le bassin amont dépasse 2 000 km².

    { "fleuves": [ {"n":"le Saint-Laurent"|null, "o":1..5, "p":[x0,y0,dx,dy,...]}, ... ] }

`o` : 1 très grand fleuve (> 500 000 km² en amont), 2 (> 100 000), 3 (> 20 000), 4 (> 5 000), 5 (> 2 000).
Les points vont de la source vers l'embouchure ; dixièmes de km, deltas.

### Tuiles de détail (chargées autour de la vue et des armées)

Tuile (i, j) : x de i*192 à (i+1)*192 km, y de j*192 à (j+1)*192 km.

`carte/monde/t/r_<i>_<j>.png` : 128 × 128 px, 1,5 km par case (tuiles '1' et '2').
- R, G : altitude (même codage), B : octet de terrain.

`carte/monde/t/m_<i>_<j>.png` : 384 × 384 px, 500 m par case (tuiles '2' seulement).
- R : 255 terre, 0 eau (mer ou grand lac). G, B : 0.

Les tuiles '1' n'ont pas de masque (toute terre) ; les tuiles '0' n'ont aucun fichier.

## Octet de terrain (canal B)

    bits 0-4 : biome (écorégions WWF/RESOLVE 2017, BIOME_NUM) :
       0 mer   1 forêt tropicale humide   2 forêt tropicale sèche   3 forêt tropicale de conifères
       4 forêt tempérée de feuillus       5 forêt tempérée de conifères   6 forêt boréale (taïga)
       7 savane tropicale   8 prairie tempérée (prairie, pampa)   9 prairie inondable
      10 prairie d'altitude   11 toundra   12 maquis méditerranéen   13 désert et steppe aride
      14 mangrove   15 glace ou roche nue
    bit 5 (32)  : marais ou tourbière (GLWD classes 4 à 9)
    bit 6 (64)  : lac ou eau intérieure
    bit 7 (128) : case traversée par un fleuve de la liste fleuves.json

Le moteur décide ce qui compte comme forêt pour le jeu (par exemple, en Europe de 1607,
la forêt tempérée de feuillus est en grande partie défrichée).

## Sources

| Donnée | Jeu public | Licence |
|---|---|---|
| Côtes, lacs, noms des fleuves | Natural Earth 10 m (land, minor_islands, lakes, rivers_lake_centerlines) | domaine public |
| Relief et profondeurs | ETOPO 2022, 60 secondes (NOAA NCEI) | domaine public |
| Fleuves | HydroRIVERS v1.0 (HydroSHEDS) | libre avec attribution |
| Biomes | Ecoregions 2017 (RESOLVE) | CC-BY 4.0 |
| Marais | GLWD niveau 3 (WWF) | libre pour usage non commercial |
| Climat | Köppen-Geiger 1991-2020, 1 km (Beck et al. 2023) | CC-BY 4.0 |

## Marge orientale de la campagne 1607

Le fond d'origine reste large de 11 300 km. Le client lit en plus 100 km à l'est, sans déplacer l'origine. Relancer `python3 outils/carte/marge_est.py` depuis la racine après avoir produit les côtes (NumPy, Pillow, curl, accès Internet).

- `est1.png` (100 × 14 700) rasterise les anneaux de terre de cotes.json à 1 km.
- `est6.png` (16 × 2 450) complète les 1 884 colonnes de relief, centres de 11 307 à 11 397 km. Altitude en mètres = 256 R + V − 11 000. Source [Mapzen Terrain Tiles](https://registry.opendata.aws/terrain-tiles/), Terrarium niveau 5, échantillonné sans fraction de mètre.
- Les biomes et climats de cette bande sont extrapolés. Pas de tuiles fines supplémentaires. Le voile d'exploration des sauvegardes à 565 colonnes est relu ligne par ligne à 570 colonnes.

[Crédits des fournisseurs de relief](https://github.com/tilezen/joerd/blob/master/docs/attribution.md)

```
* ArcticDEM terrain data DEM(s) were created from DigitalGlobe, Inc., imagery and
  funded under National Science Foundation awards 1043681, 1559691, and 1542736;
* Australia terrain data © Commonwealth of Australia (Geoscience Australia) 2017;
* Austria terrain data © offene Daten Österreichs – Digitales Geländemodell (DGM)
  Österreich;
* Canada terrain data contains information licensed under the Open Government
  Licence – Canada;
* Europe terrain data produced using Copernicus data and information funded by the
  European Union - EU-DEM layers;
* Global ETOPO1 terrain data U.S. National Oceanic and Atmospheric Administration
* Mexico terrain data source: INEGI, Continental relief, 2016;
* New Zealand terrain data Copyright 2011 Crown copyright (c) Land Information New
  Zealand and the New Zealand Government (All rights reserved);
* Norway terrain data © Kartverket;
* United Kingdom terrain data © Environment Agency copyright and/or database right
  2015. All rights reserved;
* United States 3DEP (formerly NED) and global GMTED2010 and SRTM terrain data
  courtesy of the U.S. Geological Survey.
```
