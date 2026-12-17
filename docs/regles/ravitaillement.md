# Règles du socle : ravitaillement et attrition

Références : `jeu/tests/references/ravitaillement.json`, produites par `node outils/regles/ravitaillement.cjs`.

## Ce que la règle calcule

Une armée porte des **vivres**, comptés en rations : une ration nourrit un régiment un jour. Chaque jour, elle en mange hors de ses terres et en regagne chez elle ou près d'un port. Une armée nourrie perd peu d'hommes en campagne ; une armée affamée fond. Les dépôts et les villages permettent de tenir plus longtemps loin de chez soi.

## 1. Vivres portés

- **Origine** : `FOOD_DAYS`, `armyFoodMax`, `foodDays`, bloc `012-villages`.

```
capacité         = régiments × 20 × (1,75 avec bagages)
jours de vivres  = partie entière de vivres / régiments
```

Une armée neuve part pleine. Avec bagages : 35 jours ; sans : 20.

## 2. Consommation d'un jour

- **Entrées** : régiments, bagages, vivres, situation (chez soi, garnison, ravitaillée par mer, ailleurs), type du tronçon en cours, village le plus proche à 5 km et sa relation.
- **Sortie** : vivres du lendemain, village entamé, armée affamée ou non.
- **Origine** : `armyFoodDaily`, bloc `012-villages`, avec la ration du bloc `173-gouvernement-1607`.

```
chez soi ou en garnison  : + 4 × régiments
ravitaillée par mer      : + 1,5 × régiments   (port ami non bloqué à moins de 60 km,
                                                ou flotte amie chargée à moins de 25 km)
ailleurs                 : − régiments × ROAD[type].food × ration
   ROAD.food : voie pavée 0,7 ; route 0,85 ; le reste 1 (aussi à l'arrêt)
   ration    : 1, × 1,45 en hiver local, × 1,25 train « allégé », × 0,72 « magasins mobiles »
   fourrage en passant, si vivres < 70 % de la capacité :
     prend au village le plus proche (5 km), s'il n'est pas à soi ni ruiné,
     1,5 × régiments (3 × sur un chemin), dans la limite de ce qu'il a
bornée entre 0 et la capacité ; à 0, l'armée est affamée
```

## 3. Frais du train (gouvernement de 1607)

- **Origine** : `service`, bloc `173-gouvernement-1607`. Payés à la clôture du mois.

```
brut  = arrondi au-dessus de (régiments hors de leurs murs + 2 × ceux qui sont en hiver local) / 5
frais = arrondi au-dessus de brut × (0 train allégé | 1 ordinaire | 2 magasins mobiles) × (0,5 avec la loi d'intendance)
```

## 4. Usure d'un jour

- **Entrées** : hommes du régiment, chez soi ou non, en marche ou non, garnison, ravitaillée par mer, nourrie, sur un col, saison, terrain.
- **Sortie** : hommes du lendemain.
- **Origine** : `daily`, bloc `020-simulation`, puis le multiplicateur de `lossMul` (bloc 033) appliqué par le bloc 031.

```
chez soi, à l'arrêt : + effectif plein × 0,006 (× 2 en garnison), jusqu'à l'effectif plein
chez soi, en marche : rien
ailleurs :
   taux = 0,0012 × (2,5 l'hiver) × (2 au désert)
        × 0,4 si ravitaillée par mer
        × 0,6 si nourrie, × 5 si affamée
        + 0,012 sur un col l'hiver, + 0,003 sur un col les autres saisons
   pertes = hommes × taux
multiplicateur appliqué ensuite aux pertes :
   × 1,5 en marche forcée (× 0,8 prudente), seulement en marche
   × 0,7 dans un camp fortifié prêt
   × (1 + fatigue / 200)
   × 0,65 avec un général endurci
un régiment sous 10 % de son effectif plein est dissous
```

Effectifs de 1607 (blocs 075 et 168) : 1 200 hommes pour un régiment de ligne, 1 500 pour un tercio, 500 à 600 pour la cavalerie et les tirailleurs, 240 pour une compagnie de garnison, 48 ou 64 servants pour une batterie. Ordres de grandeur, régiment de 1 200 : nourri au printemps, 0,86 homme par jour (26 par mois) ; affamé l'hiver, 18 par jour (540 par mois). Sur un col l'hiver, affamé : 32 par jour.

## 5. Dépôts, convois, lignes

- **Origine** : bloc `032-logistique`, remanié par le bloc `080-hubs`.

| Élément | Valeur |
|---|---|
| Capacité d'un dépôt | 200 + 200 × taille de la ville (rations) |
| Production par jour | (2 + 2 × taille) × (1,4 été, 1,1 automne, 1 printemps, 0,5 hiver) |
| Création | 30 or, 50 rations, ville de taille 1 ou plus, à soi |
| Entretien | 2 or par mois |
| Achat | 10 or les 100 rations |
| Convoi | 18 km/j, 250 rations au plus, intercepté par un ennemi à 5 km sans armée amie à 5 km |
| Ligne de ravitaillement | ville amie à moins de 260 km par la route, coupée par une ville hostile ou un ennemi à 8 km d'une étape |
| Effet d'une ligne ouverte | + 1 ration par régiment et par jour prise au dépôt (0,5 sans dépôt), et 40 % des pertes du jour rendues |

Les références couvrent la capacité, la production et les constantes. Les lignes et les convois dépendent du réseau de routes et ne sont pas rejoués ici ; leur portage viendra avec le réseau.

## 6. Villages

- **Origine** : `VK`, `vSt`, `villagesDaily`, `vBuy`, `vPillage`, bloc `012-villages`.

| Type | Capacité | Butin | Revenu pour sa ville |
|---|---|---|---|
| Domaine (ferme) | 25 | 3 or | 0,4 or/mois |
| Village | 60 | 6 or | 0,8 or/mois |
| Bourg | 160 | 16 or | 2 or/mois |

Un village intact part à 80 % de sa capacité et repousse chaque jour de `capacité / 100 × k` (k = 2 l'été, 1,2 l'automne, 1 au printemps, 0,3 l'hiver). On peut y **acheter** (1 or les 10 rations, arrondi au-dessus, refusé si le trésor ne suffit pas), **fourrager** (gratuit, fâche un voisin neutre de 4) ou **piller** (tout prendre, plus le butin ; le village est ruiné 240 jours et sa ville perd son revenu).

## Antique, à ne pas reprendre

- Greniers de départ romains (`HUB_GRAN` de Cannes), terre brûlée de Fabius, blé de Sicile ou d'Égypte (`buyGrain`).
- Les « délices de Capoue » des quartiers d'hiver (bloc 057), le « donativum » des mutineries (bloc 053), l'usure des éléphants (bloc 050).
- Le terrain désert d'Afrique du Nord de la carte antique (la règle « × 2 au désert » reste valable pour les déserts de la carte du monde).

## Écarté ou simplifié

L'ancien jeu nourrit une armée de six façons qui s'empilent (rations de base, dépôts, convois, lignes, réseau de hubs à trois niveaux, forts coloniaux), avec quatre couches de consommation et cinq sources d'usure. C'est trop pour « profond mais simple ».

| Couche | Bloc | Proposé |
|---|---|---|
| Réseau de hubs (3 niveaux, rayon, débit selon la route, chaîne amont à 60 %, extensions, capture à 70 %) | 080 | **Abandonner.** Un seul « dépôt » : stock, portée, coût |
| Dépôts **et** convois **et** lignes | 032 | Garder **la ligne** vers un dépôt ; les convois deviennent l'animation de la ligne, sans règle propre |
| Pays épuisé par région, en plus des villages | 058 | Abandonner : les villages qui se vident suffisent |
| Consommation ÷ 4 pour les armées coloniales, + 25 % rendu par un officier, ravitaillement par un fort | 120, 187, 123 | Fusionner dans **un seul coefficient affiché** (« Vivres : 1 ration par régiment et par jour, × 1,45 l'hiver ») ; le fort colonial devient un dépôt |
| Dysenterie des camps immobiles (25 jours) | 058 | Garder, comme une seule ligne de l'usure (« immobile hors de ses terres depuis 25 jours ») |
| Mutineries, décimation | 053 | Hors socle (moral) |
| Quartiers d'hiver | 057 | Garder simplement : une armée immobile l'hiver dans une ville à soi ne s'use pas (c'est déjà le cas « chez soi ») |
| Frais du train par mode de campagne | 173 | Garder les trois trains ; c'est un choix clair pour le joueur |

## À trancher

1. **Un seul moyen de ravitaillement loin de chez soi** : la ligne vers un dépôt (proposé), au lieu de dépôts, convois, lignes et hubs ensemble.
2. **Coefficient affiché.** Proposé : le joueur voit « X jours de vivres » et une seule ligne d'explication, pas les couches.
3. **Garnison.** Les compagnies de garnison regagnent deux fois plus vite. Proposé : garder.
