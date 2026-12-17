# Nations amérindiennes

Fil NAT de la vague 3 Godot. Temps 1 : règles pures dans `jeu/simulation/nations.gd`, prouvées par `jeu/tests/references/nations.json` (10 règles, 75 cas, `node outils/regles/nations.cjs`, `--verifier` pour contrôler). Test : `godot --headless --path jeu -s res://tests/lancer.gd -- --seulement=nations`.

Les nations sont jouées par l'IA, jamais par un joueur. Données : `jeu/donnees/1607/nations.json` (33 nations : population, guerriers, caractère, désirs, rivaux, amis, guerres de 1607, attitudes, territoire) et `cultures.json` (noms de villages).

## Règles portées (sources : blocs 131, 140 à 145)

| Règle | Fonction | Origine | Mode |
|---|---|---|---|
| Part des combattants (12 à 30 %, 22 % par défaut), guerriers | `part_guerriers`, `guerriers` | 140 `indShare`, `indWarriors` | code |
| Réputation commune : parole rompue (−1,5 × k), fâcherie des autres nations (amie de la lésée ×1,5, rivale ×0,5) | `reputation_apres_rupture`, `atteinte_attitude` | 142 `indRepHit` | code |
| Parole tenue, mot affiché | `reputation_apres_gain`, `texte_reputation` | 142 | code |
| Pression des colons : min(5 ; 1,2 × établissements) par mois, ×1,4 si la nation veut garder ses terres | `pression_colons` | 143 étape 1 | code |
| Raid entre nations en guerre (force, parti, pertes, plancher 500, tentative de prise) | `raid_entre_nations` | 143 `indRaid` | code |
| Raid sur l'établissement d'une puissance (parti, garnison, butin, pertes) | `raid_sur_puissance` | 143 `indRaidPower` | code |
| Épidémies : contacts, risque min(3,5 % ; 0,25 % × contacts), quatre maladies, cinq ans de répit | `contacts_epidemie`, `epidemie` | 144 | code |
| Guerriers en forêt (+35 %) et dans les marais (+15 %) | `bonus_foret` | 145 `odds` | code |
| Traite : ×1,5 avec traité ou monopole, nulle si une autre puissance a le monopole, × population restante (20 % au moins) | `traite` | 131 `comBonus`, 141 | code |
| Chance de déclarer la guerre à une puissance, de paix d'usure entre nations | `chance_guerre_ouverte`, `chance_paix_usure` | 143 étapes 2 et 3 | formule |

Le hasard arrive par un `Callable` (au temps 2 : `monde.hasard.reel`). Les cas fournissent leurs tirages et vérifient aussi combien en sont lus, pour que le rejeu à graine reste identique.

## Règle nouvelle : la tension par étapes

Demandée par la décision du 16 décembre : s'installer trop près sans accord ne déclenche plus d'un coup une guerre. `palier_tension(attitude, pression, accord, en_guerre)` :

| Palier | Quand | Effet proposé (temps 2) |
|---|---|---|
| 0 paix | pas de colons sur leurs terres (une cession les compte pour rien), ou un accord : pour le joueur tout traité en cours, pour l'IA une ligne de frontière ou un traité de commerce (comme le bloc 143) | aucun |
| 1 méfiance | des établissements sans accord, attitude au-dessus de −25 | l'attitude baisse chaque mois (`pression_colons`) |
| 2 guérilla | colons et attitude ≤ −25, ou attitude ≤ −70 | sans guerre déclarée : chaque mois, 30 % de chance d'un raid à demi-parti (`raid_sur_puissance(…, PARTI_GUERILLA)`) sur l'établissement le plus proche ; pièges et embuscades = pertes de vivres et de moral des colonnes en forêt (avec le fil Tr) |
| 3 guerre ouverte | déclarée : chaque mois de guérilla, chance 6 % × bellicosité au-delà de −45 (ou −70 sans colons), comme le bloc 143 | raids en plein parti, levée des guerriers, paix négociée |

**Recommandation** (à confirmer par Baptiste, le portage la suit d'ici là) : garder ces seuils, qui sont ceux de l'ancien jeu, et ajouter seulement le palier de guérilla entre les deux.

## Temps 2 (après la colonisation, fil COL)

- `preparer` : population, attitudes de départ, guerres de 1607 et réputation (50) depuis `nations.json`. Seulement des nombres et des textes dans `monde.etat["nations"]`.
- `pas` une fois par mois (le 15 comme l'ancien jeu) : pression, palier, raids, guerres entre nations, épidémies.
- Commandes : envoyer un émissaire, rencontrer en personne (compagnie sur place), proposer un traité (commerce, cadeaux, ligne de frontière, cession, alliance), intégrer une nation alliée à une colonie. Les clauses du bloc 141 servent de base ; leur valeur n'est pas encore portée.
- Commerce : la nation fournit des ressources (fourrures, vivres) aux colonies proches avec `traite` ; le branchement passe par le fil COM.
- Terres : polygone `territoire` de la fiche, sinon 110 km autour des villages (bloc 140) ; à lire dans la carte du fil K.

## Écarté ou remis à plus tard

- Missions religieuses (bloc 144) : pas avant la v1 (décision du 17 décembre). Leur place est prévue : `contacts_epidemie(…, mission)` compte déjà +3 si une mission revient.
- Choix du village pris dans un raid entre nations et fermes brûlées par un raid : temps 2, car ils dépendent de la carte et de la colonisation.
- Textes du journal de l'ancien jeu : réécrits à l'écran du temps 2.

## Choix faits

- Les tirages au hasard sont fournis dans l'ordre de l'ancien jeu ; le tirage du village pris est laissé au temps 2.
- Paix d'usure : l'ancien jeu tire d'abord, puis refuse la paix si l'une des nations est alliée d'une puissance contre l'autre. `chance_paix_usure` ne connaît pas l'alliance ; l'appelant du temps 2 tire, puis teste l'alliance, pour garder l'ordre des tirages.
- Assaut : `bonus_foret(…, assaut)` doit recevoir vrai pour tout assaut, y compris sur le lieu d'indice 0 (l'ancien jeu teste `b.assault != null`).
- Épidémie : une nation sans village ne tire rien. Quand les missions reviendront, l'ancien jeu tire une fois de plus après la vague (une chance sur deux de blâmer la mission, −8 d'attitude) : à ajouter à la suite de `epidemie`.
- `traite_commerce` compte ensemble les traités du joueur et ceux de l'IA (l'ancien jeu les tenait dans deux listes).
