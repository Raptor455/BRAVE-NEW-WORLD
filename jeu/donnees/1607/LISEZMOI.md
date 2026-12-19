# Données de 1607

Les données historiques du départ, au printemps 1607, sorties du code de l'ancien jeu navigateur. La simulation Godot les charge avec `JSON.parse_string`. Rien n'y est antique.

**Ne pas modifier ces fichiers à la main.** Ils sont fabriqués par `outils/donnees/extraire.cjs` à partir des blocs gelés de `src/campagne` et des tables de lieux du projet Godot, sauf `routes.json` (voir plus bas).

```
node outils/donnees/extraire.cjs               # réécrit les fichiers
node outils/donnees/extraire.cjs --verifier    # échoue si un fichier ne correspond plus aux sources
godot --headless -s outils/donnees/verifier_godot.gd   # charge chaque fichier dans Godot
```

Le vérificateur contrôle aussi les renvois (capitales, lieux des armées, ports des flottes, villages, amis et rivaux des nations, pays et régions des localités, routes), les doublons, l'absence de termes antiques et la taille (moins de 1 Mo par fichier).

## Règles communes

- Chaque fichier a un champ `version` (entier, 1 aujourd'hui) et un champ `sources` (blocs d'origine et références historiques citées dans le code).
- Les identifiants sont ceux de l'ancien jeu (`fra`, `paris`, `iro`, `four`…), pour que les sauvegardes restent lisibles. Ils ne changent jamais ; les suffixes `240` et `250` de certaines localités en font partie.
- L'ordre des listes `lieux` compte : les anciennes sauvegardes désignent un lieu par son rang. Tout nouveau lieu s'ajoute à la fin.
- Longitudes et latitudes en degrés décimaux (ouest et sud négatifs). Montants en or, unité de compte du jeu.
- Un champ absent veut dire « sans objet ». `null` veut dire « inconnu ».

## puissances.json

| Champ | Contenu |
|---|---|
| `puissances` | Par identifiant (`fra`, `ang`, `esp`, `hol`, `por`, `sue`, `dan`) : `nom`, `couleur` (rouge, vert, bleu de 0 à 255), `couleur_css`, `capitale` (identifiant de `lieux.json`), `tresor` de départ, `jouable`, `revenu_des_villes` (multiplicateur provisoire du revenu), `souverain`, `accroche` et `situation` (textes de l'écran de départ, pour les puissances jouables), `generaux` (dans l'ordre d'arrivée). |
| `relations` | Relations de départ autres que la paix ordinaire : `a`, `b`, `etat` (`paix` signée, `alliance`). Aucune guerre au printemps 1607. |
| `armees` | Armées de départ : `puissance`, `lieu`, `regiments` (nombre), `general`, `moral` (si imposé), `composition` (type d'unité et nombre, si imposée ; sinon l'armée type de `effectifs.json`). |
| `flottes` | Flottes de départ : `puissance`, `port`, `nom`, `navires` (type et nombre : `galion`, `fregate`, `flute`, `sloop`). |
| `etats_neutres` | États d'Europe non jouables : `nom`, `couleur`, `lieux` (nombre de lieux tenus), `reste_neutre` (vrai à partir de 3 lieux : l'État ne se rallie pas en bloc). |
| `liens_de_couronne` | Les quatre liens possibles entre une compagnie et une couronne, avec leur libellé. |

## lieux.json

Les lieux de la carte du monde, Europe et Amériques.

| Champ | Contenu |
|---|---|
| `tailles`, `genres` | Légendes des codes ci-dessous. |
| `lieux` | Lieux existant au printemps 1607 : `id`, `nom`, `lon`, `lat`, `maitre` (puissance, État neutre ou nation amérindienne), `taille` (0 à 3), `port`, `fondation` (année, négative avant notre ère, `null` si inconnue), `genre` (`v`, `f`, `c`, `m`, `n`), `note`. |
| `sites` | Lieux fondés de 1608 à 1713, à fonder en cours de partie : `id`, `nom`, `lon`, `lat`, `fondateur` historique, `taille` visée, `port`, `annee`, `genre`, `pres` (lieu existant à moins de 15 km, s'il y en a un), `note`. |
| `liaisons_maritimes`, `detroits` | Paires d'identifiants de lieux reliés par une route de mer habituelle ou par un détroit. |
| `regions` | Noms de régions de 1607 à écrire sur la carte : `nom`, `lon`, `lat`. |

## localites.json

Le réseau détaillé de la campagne en Europe (version V250 du projet Godot) : villes, bourgs, villages, domaines et passages.

| Champ | Contenu |
|---|---|
| `pays` | Identifiant et nom des pays couverts. |
| `regions_de_france` | Identifiant et nom des régions de France. |
| `genres` | Légende des genres de lieux. |
| `lieux` | `id`, `nom`, `lon`, `lat`, `pays`, `region` (France seulement), `province`, `genre` (`chef`, `ville`, `bourg`, `village`, `domaine`, `pont`), `bien` (production ou rivière), `fort` (niveau 0 à 3 ; en Normandie, Picardie et Île-de-France, les places fortes de niveau 1 de l'ancien moteur, `jeu/outils/controle190.cjs`). |
| `routes` | Chaînes d'identifiants. Chaque paire voisine est une liaison dans les deux sens. Une liaison n'est pas une autorisation de marche. |

Un `chef` est un lieu de `lieux.json`, avec le même identifiant : c'est la position de `lieux.json` qui fait foi pour lui.

## routes.json

Les tronçons de route entre lieux, ce dont la marche a besoin. Fabriqué à part, par `outils/donnees/routes.cjs`, parce que longueurs et terrain dépendent du relief : l'outil ouvre l'ancien jeu sans écran (édition hors ligne, comme la CI) et relève ses propres calculs.

```
BNW_MONDE=<édition hors ligne> node outils/donnees/routes.cjs [--verifier]
```

| Champ | Contenu |
|---|---|
| `types` | Légende des types de tronçon (`route`, `piste`, `mer`, `detroit`… ; `via`, `chemin` et `col` existent dans les règles mais aucun tronçon de 1607 ne les porte encore). |
| `troncons` | `a`, `b` (identifiants de `lieux.json` ou `localites.json`, dans les deux sens), `km` (longueur du tracé sur le relief, pas la ligne droite), `type`, `tf` (facteur de terrain, 0,55 à 1, bloc 014 `edgeStats`), `sommet` (altitude du point le plus haut, en m, pour la neige), `reseau` (`atlas` : routes de la carte du monde de l'ancien jeu ; `localites` : liaisons du réseau d'Europe, tracées par la même règle que les pistes ; `complement` : grands chemins absents de l'ancienne carte, Jutland, Courlande, Finlande, golfe de Botnie), `trace` (points intermédiaires du tracé sur le relief, `x, y` en km à la suite, de `a` vers `b`, simplifiés à 150 m : la carte les dessine et la colonne les suit ; vide pour la mer). |

Une paire reliée par l'atlas garde le tronçon de l'atlas. Les liaisons de `localites.json` deviennent toutes des pistes.

## nations.json

| Champ | Contenu |
|---|---|
| `doutes` | Points historiques incertains, à relire. |
| `nations` | Par identifiant : `nom`, `nom_propre`, `exonyme`, `couleur`, `culture` (identifiant de `cultures.json`), `langue`, `capitale` et `villages` (identifiants de `lieux.json`), `chef`, `caractere` (`ambitieux`, `fidele`, `fier`, `prudent`, `belliqueux`), `desirs` (`type` parmi `commerce`, `armes`, `guerre`, `protect`, `mission`, `terres`, `or`, `butin`, et `cible` éventuelle), `rivaux`, `amis`, `guerres` ouvertes en 1607, `attitudes` de départ par puissance (de −100 à 100, absente = 0), `population`, `guerriers`, `economie`, `territoire` (contour approximatif en `[lon, lat]`, dessiné à la main, les chevauchements sont voulus), `note`, `sources`. |

## cultures.json

Les quinze familles de noms de villages amérindiens.

| Champ | Contenu |
|---|---|
| `regle` | Comment former un nom. |
| `cultures` | Par identifiant : `debuts`, `fins` (syllabes), `exemples`, `nations` qui portent cette culture. |

## marchandises.json

| Champ | Contenu |
|---|---|
| `marchandises` | Par identifiant : `nom`, `nom_en_phrase` (si le nom s'écrit autrement dans une phrase), `unite`, `prix` de base en Europe, `volume_de_saturation` (volume qui fait baisser le prix d'un tiers environ, 0 = sans effet), `couleur`, `description`, `vendue_en_europe`, `production` (multiplicateur). |
| `production_par_taille` | Production mensuelle de base selon la taille du lieu (0 à 3). |
| `longitude_des_ameriques` | À l'ouest de cette longitude, un lieu est aux Amériques. |
| `mines_d_argent` | `nom`, `lon`, `lat`. Un lieu proche produit de l'argent. |
| `pirates` | Par bande : `nom`, `chefs`, `repaires` (`nom`, `lon`, `lat`). |

L'aptitude d'un lieu à produire selon son climat est une règle, pas une donnée : elle sera portée avec le commerce.

## effectifs.json

| Champ | Contenu |
|---|---|
| `unites` | Par identifiant : `nom`, `hommes` (effectif historique ; une batterie compte ses servants), `cout`, `genre` (infanterie, tirailleurs, cavalerie, cavalerie légère, artillerie), `garnison` (vrai : ne quitte pas ses murs). |
| `armees_types` | Par puissance, et `ind` pour les nations amérindiennes : `nom`, `composition` (type d'unité et poids). |
| `echelle_des_hommes_mobilisables` | Multiplicateur des hommes mobilisables d’une ville, à la même échelle que les régiments (0,5 : moitié de l’ancienne mesure). |
| `plafond_regiments_ia`, `plafond_en_guerre` | Régiments de campagne que l'ordinateur peut solder en paix, et multiplicateur en guerre. |

## navires.json

| Champ | Contenu |
|---|---|
| `navires` | Par identifiant (`vaisseau`, `galion`, `fregate`, `sloop`, `flute`) : `nom`, `un` (nom au singulier), `prix` (or par navire à la commande), `entretien` (or par mois et par navire, moitié au port), `chantier` (jours de construction). |

## ponts.json

Les ponts des routes de l'atlas, là où elles franchissent un fleuve ou un bras de mer étroit (bloc 013, `buildBridges`). Fabriqué par `outils/donnees/ponts.cjs` (`--verifier` pour contrôler) à partir du réseau que l'ancien jeu calcule lui-même, `donnees/provinces55.json` (sorti par `outils/geographie.cjs`). La règle des ponts coupés est dans `simulation/ponts.gd`.

| Champ | Contenu |
|---|---|
| `ponts` | `id` (celui de l'ancien jeu, `a-b-n`, aussi dans `terroirs.json`), `a`, `b` (le tronçon de `routes.json`), `x`, `y` (position en km, comme les tracés), `riviere` (nom du fleuve), `route` (type du tronçon), `mer` (vrai pour un bras de mer). |

## Ce qui n'est pas ici

- Les blocs 218 et 222 (chambres, couronnes) ne contiennent que des règles, hormis les libellés des liens de couronne. Elles relèvent de l'inventaire des mécaniques.
- Les blocs 113 et 163 sont surtout des fonctions de branchement et de reprise des sauvegardes. En sont tirées : les liaisons de mer, la couleur et la règle des États neutres.
- Deux commandants de départ espagnols, le comte de Fuentes et le comte de Benavente, ne figurent pas dans la liste `generaux` : c'est ainsi dans la source.
- Les unités, les pirates et les textes de l'Antiquité sont écartés.

## buts.json

| Champ | Contenu |
|---|---|
| `fin` | Date de la paix d'Utrecht qui juge la partie (`1713-04-11`) et son jour dans l'ancien calendrier. |
| `seuils` | Score minimal de chaque verdict (`triomphe`, `victoire`, `paix`, `defaite`), avec son titre et son texte. |
| `zones` | Rectangles `[ouest, est, sud, nord]` en degrés, utilisés par les buts d'établissements. |
| `puissances` | Par puissance jouable : `fin` (texte de l'écran de fin) et `buts`, cinq buts de 20 points : `id`, `nom`, `texte`, `sorte` (`etab`, `lieux`, `garder`, `commerce`, `premier`, `traites`, `flotte`) et selon la sorte `zone`, `quantite`, `part`, `lieux`, `nouveaux`. Règles : `simulation/couronne.gd`, cahier `docs/regles/couronne.md`. |

## fleuves.json

Les cours d'eau des champs de bataille. Fabriqué par `python3 outils/donnees/fleuves.py` (vérifié par `--verifier`) à partir de `carte/monde/fleuves.json`, le tracé des fleuves de la carte du monde (Natural Earth, domaine public) : on ne garde que les morceaux qui passent à moins de 6 km d'une route ou d'un lieu.

| Champ | Contenu |
|---|---|
| `fleuves` | Morceaux de cours d'eau : `n` (nom, parfois vide), `o` (ordre : 1 grand fleuve, 5 ruisseau), `p` (points `x, y` à plat, en km, projection de `simulation/carte.gd`). |

`simulation/bataille_champ.gd` en tire le cours d'eau qui traverse le champ, avec ses gués et ses ponts (bloc 078 de l'ancien jeu).
