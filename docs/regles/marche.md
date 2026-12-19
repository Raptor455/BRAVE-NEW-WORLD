# Règles du socle : marche

Références : `jeu/tests/references/marche.json`, produites par `node outils/regles/marche.cjs`.

## Ce que la règle calcule

Une armée suit une liste de **tronçons** (étapes en ligne droite, chacune avec un type de route). À chaque pas de temps, elle avance de `vitesse × durée du pas` le long du tronçon en cours, passe au suivant quand elle l'a fini, et s'arrête au dernier. La vitesse dépend de l'armée, de la route, du terrain et de la saison. Chaque jour, la marche fatigue l'armée, et une armée très fatiguée marche moins vite.

## 1. Vitesse d'un tronçon

- **Entrées** : régiments de l'armée, type de tronçon, facteur de terrain `tf` du tronçon, saison, terrain au départ du tronçon (pour la marche hors route), et l'état de l'armée (bagages, allure, fatigue, ordre de marche, général, zone d'un fort ennemi).
- **Sortie** : km par jour.
- **Origine** : `legSpeed` et `armySpeed`, bloc `016-outils`, avec les couches des blocs 031, 032, 035, 042, 046, 058 et 123.

```
base     = vitesse du régiment le plus lent (KSPEED de son genre)
terrain  = ROAD[type].m × tf          (route, piste, voie pavée)
         = ROAD.col.m                 (col : tf ignoré)
         = ROAD.chemin.m              (chemin : tf ignoré)
         = ROAD.hors.m × TERR[terrain].m   (hors route : terrain sous l'armée)
         = 1                          (détroit franchi à pied)
boue     = ROAD[type].mud[saison]     (1 si absent)
vitesse  = base × terrain × boue
         × 1,2   juste après une bataille (a.cool)
         × 0,85  avec les bagages
         × 1,25  en marche forcée   (× 0,85 en allure prudente)
         × 0,85  si fatigue > 70
         × 0,92  avant-garde        (× 1,2 de nuit)
         × 1,12  général « bon marcheur » ; × 0,9 « lent » ; × 0,9 « âgé »
         × 0,6   dans la zone d'un fort tenu par un autre (colonies)
mer      = 55 km par jour, sans aucune couche
```

**Vitesse par genre** (`KSPEED`, bloc 002), en km par jour sur une piste de plaine :

| Genre | km/j | Régiments de 1607 |
|---|---|---|
| Infanterie | 20 | piquiers, mousquetaires, arquebusiers, tercio, compagnies |
| Tirailleurs | 22 | enfants perdus, guerriers et tireurs amérindiens |
| Cavalerie | 32 | cuirassiers, reîtres, chevau-légers |
| Cavalerie légère | 38 | dragons |
| Artillerie | 12 | canons légers et lourds |

**Routes** (`ROAD`, bloc 002) :

| Type | Facteur | Boue à l'automne | Boue l'hiver | Marge sous la neige |
|---|---|---|---|---|
| Voie pavée (`via`) | 1,35 | 1 | 0,95 | 500 m |
| Route | 1,15 | 0,95 | 0,85 | 350 m |
| Piste | 1 | 0,8 | 0,65 | 200 m |
| Chemin de terre | 0,8 | 0,7 | 0,5 | 0 |
| Col | 0,45 | 0,8 | 0,55 | 0 |
| Hors route | 0,5 | 0,85 | 0,7 | 0 |

**Terrain** (`TERR`, bloc 011) : plaine 1, forêt 0,7, désert 0,75, marais 0,65, montagne 0,55. Le `tf` d'un tronçon est la moyenne, pondérée par la longueur, de 0,75 en montagne, 0,8 en marais et 1 ailleurs, avec un plancher de 0,55 (bloc 014, `edgeStats`). Il est calculé une fois avec la carte : la règle de marche le reçoit tout fait.

Cas limites à tester : l'armée mixte va au pas de son régiment le plus lent (artillerie, 12) ; fatigue 70 exactement n'est pas ralentie, 71 l'est ; la mer ignore bagages, allure et fatigue ; un tronçon `chemin` ou `col` ignore son `tf`.

## 2. Fatigue

- **Entrées** : fatigue de la veille, en marche ou non, type du tronçon en cours, allure, saison, sol ami ou non, et à l'arrêt : où l'armée se trouve.
- **Sortie** : fatigue du jour, entre 0 et 100.
- **Origine** : `daily`, bloc `033-fatigue-allure-et-camps`. Une fois par jour.

```
en marche : + 4 (allure normale) | + 9 (forcée)
            (l'allure prudente est retirée juste avant ce calcul : elle compte + 4)
            + 4 sur un col | + 1,5 hors route ou sur un chemin
            + 1,5 l'hiver hors de ses terres
à l'arrêt : − 20 dans une ville à soi ou en garnison
            − 15 dans un camp fortifié prêt
            − 6  dans un camp en travaux
            − 8  ailleurs
bornée entre 0 et 100
```

Effets de la fatigue ailleurs : vitesse × 0,85 au-dessus de 70 (plus haut), usure × (1 + fatigue / 200) (voir `ravitaillement.md`), moral cible − 10 au-dessus de 60, combat affaibli au-dessus de 20 et 30 (blocs 031 et 044, du ressort du fil bataille).

## 3. Trajet complet

- **Entrées** : tronçons `[km, type, tf]`, jour de départ, armée.
- **Sortie** : durée en jours (au 1/64 près), fatigue à l'arrivée, position et fatigue à la fin de chaque jour.
- **Origine** : la boucle de marche de `tick` (bloc 020), qui recalcule la vitesse au début de chaque morceau de tronçon, et la fatigue ci-dessus jouée à chaque jour franchi.

Les références rejouent la boucle d'origine à 64 pas par jour. C'est ce que la V250 fait déjà en GDScript (`deplacement.gd`, `calendrier.gd`) ; le portage doit retrouver ces durées au pas près. Exemple : 100 km de piste au printemps avec bagages prennent 5,890625 jours (17 km par jour) et laissent une fatigue de 20 ; sans bagages, 5 jours pile.

La vitesse change en cours de route quand la saison change (boue), quand la fatigue passe 70, et à chaque nouveau tronçon. Elle ne change pas au milieu d'un pas.

## 4. Neige et routes fermées

- **Entrées** : saison du calendrier, latitude, type de tronçon, altitude du point le plus haut.
- **Sorties** : limite des neiges, plafond de la marche hors route, tronçon fermé ou non.
- **Origine** : `SNOW`, `HLIM`, `snowAt`, `hlimAt`, `COL_ALT`, `edgeSnow`, bloc `014-routes`.

```
limite d'été selon |latitude| : 5 000 m sous 20°, puis 5 000 → 4 000 m de 20° à 35°,
  4 000 → 3 000 m de 35° à 46°, 3 000 → 1 500 m de 46° à 60°, puis −90 m par degré (300 m au moins)
hors de l'été : limite d'été − k × (3 000 − SNOW[saison locale]), k = (|latitude| − 15) / 30 borné à [0, 1]
  SNOW : printemps 2 000, été 3 000, automne 2 300, hiver 1 500
plafond hors route = limite − (SNOW − HLIM) de la saison locale, 600 m au moins
  défaut de l'ancien jeu, à ne pas porter : au sud, hlimAt inverse la saison puis snowAt l'inverse
  une seconde fois ; la limite y est donc celle de la saison du calendrier (l'été de Paris donne au Chili
  un plafond plus haut que la limite des neiges). Les références gardent ce défaut tel quel ; le portage
  corrige et ajuste les quatre cas « à -33° » du plafond.
  HLIM : printemps 1 800, été 2 400, automne 1 900, hiver 1 150
col fermé   si son altitude > limite
route fermée si son sommet > limite + marge de sa classe (table des routes)
mer et détroit : jamais fermés
```

Une armée qui arrive sur un tronçon fermé s'arrête et le jeu se met en pause ; le chemin est refusé à la planification.

## Antique, à ne pas reprendre

- Le nom « voie romaine » du type `via` : garder le type, le renommer « grand chemin pavé » ou « chaussée ».
- Le genre `eleph` (15 km/j), les régiments antiques de `UT`.
- La liste `COL_ALT` des cols alpins nommés reste juste en 1607 ; le terrain `desert` d'Afrique du Nord (bloc 011, carte antique) ne sert plus sur la carte du monde.

## Écarté ou simplifié

| Couche | Bloc | Proposé |
|---|---|---|
| Huit couches empilées sur la vitesse | 016 à 123 | **Une seule fonction**, avec les multiplicateurs listés plus haut dans cet ordre |
| Ordres de marche avant-garde et nuit (vitesse, embuscades) | 046, 050 | **Rétablis** (parité V250, AR-74→76) dans `simulation/marche_ordres.gd` : avant-garde ×0,92, nuit ×1,2 et +5 de fatigue par jour, camp fortifié (1 jour de travaux à 6, puis 15), embuscade en terrain couvert (tronçons de montagne ou de marais à 12 km, faute de terrain sous un point), refus de la bataille |
| Allure prudente, remise à zéro chaque soir | 032, 033 | Abandonner : deux allures suffisent (normale, forcée) |
| Fourrageurs, raids, éclaireurs (30 et 40 km/j) | 035 | Hors socle (détachements) |
| Levée du camp (vitesse presque nulle) | 042 | Remplacer par un état « lève le camp » d'une demi-journée |
| Fatigue modulée par l'endurance des unités composées | 004 | Abandonner avec l'atelier d'unités |
| Fatigue des ruses, sièges, coupes de bois | 050, 052, 075 | Hors socle |
| Ponts coupés et rebâtis | 013 | Garder (règle simple, déjà dans le moteur de chemin) ; hors des références de ce cahier |

Il n'y a dans l'ancien jeu ni gué, ni bac, ni crue, ni temps de traversée : on passe un fleuve par un pont, sans délai, ou on fait le détour.

## À trancher

1. **Bagages.** Avec bagages, l'infanterie fait 17 km/j au lieu de 20, mais porte 35 jours de vivres au lieu de 20. Proposé : les garder, c'est un vrai choix lisible.
2. **Saison de la boue.** L'ancien jeu lit la saison du calendrier pour la boue, mais la saison locale pour la neige. Proposé : saison locale partout.
3. **Fleuves.** Proposé : garder « on passe par un pont » pour le socle, et noter les gués et bacs comme idée pour les colonies (Saint-Laurent, Mississippi).

## Déplacement libre (Godot, AF-3)

Une armée va à un lieu ou à n'importe quel point de la carte (`marcher` avec `{armee, vers}` ou `{armee, x, y}` en km).

- **Trajet** : hors route jusqu'à un lieu du réseau, les routes, puis hors route jusqu'au point. Autour d'un point libre, on essaie les quatre lieux les plus proches qu'on atteint sans traverser la mer. Si la ligne droite à travers champs coûte moins, l'armée la prend. Dans ce choix, 1 km hors route pèse 2 km de route.
- **Entre deux lieux**, on suit toujours les routes, comme avant.
- **Mer** : un point en mer est refusé ; une ligne droite qui passe par la mer n'est jamais prise (grille de mer de 12 km, celle des flottes). Près d'un lieu, la mer ne compte pas sur 18 km, pour les ports.
- **Arrêt en rase campagne** : l'armée garde sa position, se sauvegarde, et repart de là. Elle se repose comme en campagne (−8 de fatigue par jour).
- **En route**, un nouvel ordre laisse l'armée finir son tronçon ou le quitter à travers champs, selon le plus court.
- **Aperçu** : distance, durée, jour d'arrivée, fatigue estimée à l'arrivée, jours de vivres portés, tracé point par point avec les jours cumulés.

Pas encore dans la simulation, faute de données de relief et de fleuves : le terrain sous l'armée (tout compte comme plaine hors route), le plafond d'altitude hors route, les fleuves sans pont. On ne quitte ou rejoint une route qu'à un lieu, pas en son milieu.
