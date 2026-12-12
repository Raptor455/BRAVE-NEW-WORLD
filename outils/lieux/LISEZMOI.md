# Lieux de 1607 et nations amérindiennes

Base de données des lieux du scénario 1607 (Brave New World) et des nations amérindiennes vers 1607-1650.
Elle produit les blocs de données `src/campagne/110` à `112` ; le bloc `113` (écrit à la main) les branche.

## Fichiers

| Fichier | Contenu |
|---|---|
| `europe.json` | 110 lieux d'Europe et des côtes atlantiques de l'Ancien Monde au printemps 1607, 14 sites fondés après 1607 |
| `europe-lot2.json` | lot 2 (ticket 20) : 85 villes d'Italie, de Suisse et du Saint-Empire, avec population vers 1600 et ouvrages de référence par ville |
| `ameriques.json` | 100 lieux européens des Amériques au printemps 1607, 67 sites fondés de 1608 à 1713 |
| `nations.json` | 33 nations : territoire approximatif, villages, chef, caractère, désirs, rivaux, alliés, population, sources ; syllabes des 15 cultures |
| `fabriquer_lieux.py` | corrections (doublons, anachronismes), vérification sur la carte du monde, écriture des blocs 110-112 |
| `terre.py` | projection et masque terre/mer de `carte/monde` (500 m sur les côtes) |

Chaque fichier JSON a une liste `doutes` : ce qui est incertain y est écrit plutôt qu'inventé.

## Refaire les blocs

```
python3 outils/lieux/fabriquer_lieux.py          # écrit src/campagne/110-112
python3 outils/assembler.py
node outils/controle/controle.js seul=lieux      # essai ?carte=monde&lieux=1607 : cohérence + 30 jours
```
`--verifier` n'écrit rien et échoue si les blocs ne correspondent plus aux JSON.

## Choix faits

- **Sources.** La requête Wikidata de `assets.md` n'a pas pu tourner (hôte bloqué par le réseau du conteneur) : les lieux sont
  triés à la main, de mémoire, avec les doutes notés. Les territoires amérindiens sont dessinés à la main d'après les cartes
  citées dans `sources` (Handbook of North American Indians, Tanner…) : il n'existe pas de donnée libre fiable pour 1607.
- **Départ au printemps 1607.** Jamestown (14 mai 1607) existe ; Port-Royal (abandonné à l'été 1607) existe, taille 0 ;
  Québec (1608) est un site à fonder. Les Provinces-Unies n'ont rien de permanent aux Amériques.
- **Portugal.** Union ibérique en 1607, mais les lieux portugais gardent le maître `por` (puissance jouable).
- **Tadoussac** est un lieu innu (rassemblement, traite française saisonnière) : un seul lieu, plus de doublon.
- **« Kebec (Innus) »** du bloc 007b devient Pessamit (village innu de la Côte-Nord).
- **Sites près d'un lieu existant** (Plymouth sur Patuxet, Sault-Sainte-Marie sur Bawating…) : champ `pres`. Fonder là
  demande l'accord du maître du lieu (traité de cession de terres) ou sa disparition.
- **Points en mer** : un point de côte tombé dans la mer du masque à 500 m est poussé à la terre la plus proche (8 km au plus).
  São Tomé et Luanda sont hors de la carte et retirés.
- **Puissances en 1607 dans l'essai** `?lieux=1607` : la France joue en `car` et l'Angleterre en `rom` comme dans le bloc 007b,
  en attendant le registre des puissances ; les vraies clés (`fra`, `ang`, `esp`, `por`, `hol`, `sue`, `dan`) sont dans les données.

## Ajouter des lieux de départ sans casser les sauvegardes (lot 2 et suivants)

Les armées, flottes et trajets d'une partie sauvegardée désignent les lieux par leur numéro dans `LIEUX_1607`.
Un lieu ajouté après coup va donc dans un fichier de lot (`europe-lot2.json`, champ `lot` posé par le script) : le script écrit
les lots **à la fin** de `LIEUX_1607`, après les villages amérindiens, et les numéros des anciens lieux ne bougent pas.

Le bloc `163-lieux-reprise` s'occupe du reste à la reprise d'une partie plus ancienne (repérée par `S.lieux`, le nombre de lieux
de départ connu de la partie ; absent = 312) : numéros des villes fondées en cours de partie décalés, trajets en cours gardés sans
numéro d'arête, maître de 1607 et garnison de début de partie pour chaque lieu ajouté. Pour un lot 3, ajouter le fichier dans
`charger()` avec `lot = 3` ; rien d'autre à changer.

Contrôle : `node outils/controle/lieux-reprise.js` relit deux sauvegardes figées à 312 lieux (dont une avec une ville fondée et
des armées en marche) et compare maîtres, armées, destinations et flottes.

## Lot 2 : choix faits

- **Périmètre.** Italie du Nord et du Centre, Suisse, Saint-Empire, plus Bari, Messine et Cagliari pour que chaque juridiction du
  bloc 150 ait au moins une ville. Pologne, Hongrie, Balkans et Italie du Sud détaillée : lots suivants.
- **Maîtres.** Neuf neutres nouveaux : `pap`, `tos`, `gen`, `man`, `par`, `mod`, `luc`, `urb`, `lor`. Tout le Saint-Empire reste `emp`.
  L'Espagne reçoit 9 villes (Crémone, Pavie, Côme, Alexandrie, Bari, Messine, Cagliari, Luxembourg, Dole).
- **Sources.** Ouvrages cités dans `europe-lot2.json` (Bairoch, Malanima, De Vries, Wilson, Köbler), consultés de mémoire : aucune base en
  ligne n'était joignable. Les `doutes` du fichier disent ce qui reste à vérifier.
- **Provinces.** Dans le bloc 011 (section TERR-RASTER), la province d'une ville s'arrête à la limite de sa juridiction du bloc 150
  quand un croquis existe : franchir une limite coûte 150 km de détour. Les croquis réduits à un noyau urbain (Hambourg, Lübeck, Brême)
  ne comptent pas. Cagliari et Bastia, seules sur leur île, n'ont pas de route de terre.
