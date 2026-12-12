# Fabrication de la carte Europe + Amériques

Ces scripts fabriquent `carte/monde/` (le format est fixé dans `FORMAT.md`) à partir de jeux
de données publics. Les sources téléchargées vont dans `outils/carte/sources/`, ignoré par git.

| Fichier | Rôle |
|---|---|
| `telecharger.py` | télécharge les sources (chacune facultative, reprise possible) |
| `fabriquer.py` | lit les sources et écrit `carte/monde/` |
| `verifier.py` | relit `carte/monde/`, contrôle le format, affiche les villes de référence |
| `demo_sources.py` | fabrique de fausses sources minuscules pour essayer sans réseau |
| `projection.py` | projection (mêmes formules que `prj` / `unprj` du moteur) |
| `noms.py` | noms français des grands fleuves et lacs |

## Installation

Python 3.10 ou plus récent, Linux ou macOS (sous Windows, utiliser `-j 1`).

    pip install numpy pillow shapely pyshp scipy netCDF4 rasterio

Versions essayées : numpy 2.5, Pillow 13, shapely 2.2, pyshp 3.1, scipy 1.18, netCDF4 1.7.5,
rasterio 1.5.2 (les roues pip de rasterio contiennent GDAL, rien d'autre à installer).

## Fabriquer la carte

Depuis la racine du dépôt :

    python3 outils/carte/telecharger.py
    python3 outils/carte/fabriquer.py -j 4
    python3 outils/carte/verifier.py
    python3 outils/carte/alleger.py      (copies WebP légères chargées par le jeu)

`telecharger.py` saute les fichiers déjà présents et continue si une source échoue, puis dit
lesquelles manquent. On peut le relancer autant de fois qu'il faut, ou ne prendre que
certaines sources : `--liste` les affiche, `--seulement etopo,koppen` les choisit.

Sources indispensables : `ne_land` (côtes) et `etopo` (relief). Les autres sont facultatives ;
sans elles : pas de nom de fleuve, pas de lac, biome 4 partout, pas de marais, pas de climat,
pas de fleuve.

### Options de `fabriquer.py`

- `--zone x0,y0,x1,y1` : seulement les tuiles qui touchent ce rectangle (km de jeu). Les images
  6 km et `monde.json` déjà présents sont complétés, pas remplacés ; `cotes.json` et
  `fleuves.json` sont réécrits pour la zone seulement (c'est fait pour les essais).
  Exemple, la Manche : `--zone 9000,2300,10200,3500`.
- `--sans-tuiles` : n'écrit pas `carte/monde/t/` (couche 6 km, côtes et fleuves seulement).
- `-j N` : nombre de processus (par défaut, tous les cœurs).
- `--arrondi-mer M` : dans les tuiles de 1,5 km, profondeurs au-delà de 50 m arrondies à M m
  (10 par défaut, 1 pour les valeurs exactes). Les PNG sont plus légers ; la couche 6 km reste exacte.
- `--sources DOSSIER`, `--sortie DOSSIER` : autres dossiers que `sources/` et `carte/monde/`.

### Durées et place (estimations, pas encore mesurées sur les vraies données)

- Téléchargement : environ 3,5 Go (dont Köppen-Geiger 1 à 2 Go et ETOPO 0,5 Go).
- Disque : prévoir 10 Go en tout pour `sources/` (archives plus fichiers décompressés).
- Mémoire : 4 Go au moins, 8 Go conseillés avec `-j 4`.
- Fabrication : 20 à 60 minutes avec `-j 4` (lecture des écorégions et des fleuves quelques
  minutes, puis les 77 bandes de tuiles).
- Résultat : visé sous 60 Mo (environ 2 000 tuiles de relief et 1 500 masques). Le total est
  affiché à la fin ; s'il dépasse, essayer `--arrondi-mer 20`.

### Fichiers posés à la main

Si un téléchargement échoue, on peut poser le fichier dans `outils/carte/sources/` :

- Köppen-Geiger (Beck et al. 2023, figshare, article 21789074) : `koppen_geiger_tif.zip`
  tel quel, ou seulement `koppen/1991_2020/koppen_geiger_0p00833333.tif` (1 km). À défaut,
  `koppen_geiger_0p1.tif` marche aussi, en plus grossier.
- GLWD niveau 3 : `GLWD_level3.zip`, ou le dossier `glwd_3/` (grille ArcInfo, avec `hdr.adf`),
  ou un GeoTIFF dont le nom contient « glwd ».
- ETOPO : `ETOPO_2022_v1_60s_N90W180_surface.nc` (ou la version `.tif` du même nom).
- Les autres : le nom de fichier affiché par `telecharger.py --liste`.

Les adresses de Köppen-Geiger (`URL_KOPPEN`) et de GLWD (`URL_GLWD3`) sont en tête de
`telecharger.py` : elles n'ont pas pu être vérifiées et sont les premières à corriger.

## Essayer sans réseau

    python3 outils/carte/demo_sources.py
    python3 outils/carte/fabriquer.py --sources outils/carte/sources_demo \
            --zone 9000,2300,10200,3500 --sortie /tmp/monde_demo
    python3 outils/carte/verifier.py --dossier /tmp/monde_demo

Les sources de démonstration (`sources_demo/`, ignoré par git) ont les mêmes formats et noms de
champs que les vraies, sur une géographie inventée autour de la Manche. Ne pas écrire la démo
dans `carte/monde/` : elle n'a rien à faire dans le dépôt.

## Choix de fabrication

- Projection : chaque case est échantillonnée en son centre, après passage en lon/lat par la
  projection inverse. Relief à 1,5 km : bilinéaire dans ETOPO.
- Relief à 6 km : chaque case regroupe 4 × 4 cases de 1,5 km. Sur terre, max(moyenne,
  (moyenne + maximum) / 2), pour ne pas trop aplatir les sommets ; en mer, la moyenne.
- Masques à 500 m : terres et petites îles de Natural Earth, moins les lacs de plus de 20 km².
  La classe de chaque tuile vient d'un test géométrique ; une tuile « 2 » dont le masque sort
  tout plein ou tout vide devient « 1 » ou « 0 ».
- Biomes : BIOME_NUM des écorégions ; « Rock and Ice » donne 15, « Lake » donne le bit lac et
  le biome des voisins. Les cases de terre sans écorégion prennent le biome le plus proche.
- Bit lac : lacs Natural Earth (les réservoirs sont exclus : pas de barrages en 1607), écorégion
  « Lake », GLWD classes 1 (lac) et 3 (fleuve large). Bit marais : GLWD classes 4 à 9. À 6 km,
  ces bits sont mis si au moins 4 des 16 sous-cases les ont ; le bit fleuve si une seule l'a.
- Climat : classe la plus fréquente des 16 sous-cases (en mer : 0).
- Fleuves : tronçons HydroRIVERS de bassin amont >= 2 000 km², chaînés en suivant NEXT_DOWN
  (à chaque confluence, la chaîne continue par l'affluent au plus grand bassin), coupés là où
  la classe `o` ou le nom changent, simplifiés à 0,7 km. Nom : ligne Natural Earth la plus
  proche (moins de 8 km), traduite par `noms.py`, et propagé à toute la chaîne.
- Côtes : simplifiées à 1 km, îles et lacs de moins de 20 km² retirés. Les anneaux ne répètent
  pas leur premier point (fermeture implicite). Un trou dans une terre va dans `lacs` avec
  `"n": null` ; une île dans un lac va dans `terre`.
- Tout ce qui est à plus de 400 km du cadre de la carte est retiré avant projection (le cadre
  entier est à moins de 112° du centre ; on ne projette jamais l'autre hémisphère).

## Crédits à mettre dans le jeu

> Données géographiques : Natural Earth (domaine public, naturalearthdata.com) ;
> ETOPO 2022, NOAA National Centers for Environmental Information (domaine public) ;
> HydroRIVERS v1.0, Lehner B. et Grill G. (2013), HydroSHEDS, www.hydrosheds.org ;
> Ecoregions 2017 © RESOLVE, Dinerstein E. et al. (2017), licence CC-BY 4.0 ;
> Global Lakes and Wetlands Database niveau 3, Lehner B. et Döll P. (2004), WWF ;
> climat Köppen-Geiger 1991-2020, Beck H. E. et al. (2023), Scientific Data, licence CC-BY 4.0.
> Données transformées (projection, simplification, rééchantillonnage).

Attention : GLWD est libre pour un usage non commercial seulement. Si le jeu devient payant,
retirer le bit marais (fabriquer sans `GLWD_level3.zip`) ou passer à GLWD v2 (CC-BY 4.0).
