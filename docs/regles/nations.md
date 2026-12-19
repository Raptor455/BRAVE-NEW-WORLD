# Nations amérindiennes

Fil NAT de la vague 3 Godot. Temps 1 : règles pures dans `jeu/simulation/nations_regles.gd`, prouvées par `jeu/tests/references/nations.json` (10 règles, 75 cas, `node outils/regles/nations.cjs`, `--verifier` pour contrôler). Test : `godot --headless --path jeu -s res://tests/lancer.gd -- --seulement=nations`.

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

**Adopté par Baptiste le 17 décembre 2026** : garder ces seuils, qui sont ceux de l'ancien jeu, et ajouter seulement le palier de guérilla entre les deux.

## Temps 2 : branché dans la partie

`jeu/simulation/nations.gd` tient l'état (`monde.etat["nations"]`, décrit en tête du script) ; test `jeu/tests/test_nations_partie.gd`.

- **Départ** : population, attitudes et guerres de 1607 lues dans `nations.json` ; réputation 50 ; les établissements déjà sur leurs terres en 1607 (Jamestown, Concepción…) ne pressent pas.
- **Terres** : contour `territoire` de la fiche, sinon 110 km autour des villages (bloc 140). Calculées une fois, hors de l'état.
- **Chaque mois** : traités échus (+2 ou +3 de réputation) ou rompus (ligne franchie : −20, et les autres nations se fâchent) ; pression des colons ; palier de tension ; guérilla (30 %, demi-parti) ou guerre ouverte (45 % de raid par mois) ; paix des couronnes après 150 jours (bloc 143) ; guerres entre nations (raids, paix d'usure, rivaux qui s'attaquent) ; épidémies.
- **Raids** : sur le lieu du camp le plus proche (moins de 320 km), garnison lue dans les sièges, butin pris au trésor par `Economie.payer`.
- **Ordres d'une compagnie** : `nations_visite` {nation, mode} — émissaire (60 or, +4) ou rencontre en personne (compagnie à moins de 60 km d'un village, sans frais, +8), gain × (0,5 + réputation/100), une visite par mois ; en guerre, remonter au-dessus de −40 ramène la paix. `nations_traite` {nation, clause} — commerce (attitude 5), ligne de frontière (−20), alliance (40, après le commerce) ; +4 d'attitude à la signature.
- **Ordres d'une couronne** (parité V250, chantier X1) : en mode pays, les mêmes ordres partent au nom de la couronne du joueur (`commandes/nations_commun.gd`) ; la rencontre en personne se fait avec une de ses armées à moins de 60 km.
- **Clauses du bloc 141** : `cadeaux` {or : 30, 60, 100 ou 150} (attitude −60, remis chaque avril : +3, sinon parole rompue) ; `cession` (attitude 30, pas pendant une ligne de frontière ; plus de pression des colons) ; `monopole` (attitude 25, après le commerce, un seul camp par nation : `traite_de` rend 0 aux autres, qui n'achètent plus à ses villages) ; `alliance` : 2 partis de guerriers (3 si la nation a plus de 2 500 guerriers) au village principal tout de suite, puis 2 chaque avril si l'armée a disparu, la nation perd 120 habitants par parti.
- **IA des couronnes** (bloc 143, `indAiPowers`) : en février, mai, août et novembre, une couronne de l'ordinateur voisine d'une nation en paix ou en méfiance fait un geste par nation : émissaire si l'attitude est sous 35 (trésor > 250, un tous les six mois), sinon cession (attitude ≥ 30, trésor > 200) ou ligne de frontière si ses colons pressent, sinon commerce, sinon alliance si elle est en guerre en Europe. Sans tirage, avec les mêmes refus que le joueur.
- **Commerce** : la traite d'un comptoir saute les nations en guerre contre son camp et multiplie les achats par `traite_de` (×1,5 avec traité ou monopole, 0 si un autre tient le monopole, population restante).
- **Pour les autres domaines** : `nation_pour_colonie(monde, camp, x, y, fort)` rend le dictionnaire « nation » de `Colonisation.taux_croissance` ; `signaler_fondation(monde, camp, x, y)` (−6 tout de suite) ; `traite_de(monde, nation, camp)` pour le commerce ; `vue(monde, camp)` pour un écran ; les nouvelles du camp vont au journal.
- **Contrat avec la colonisation** : les fondations sont lues dans `monde.etat["colonisation"]["etablissements"]`, chaque entrée avec `camp`, `x`, `y` (km). Tant que la colonisation n'est pas branchée, seuls les lieux comptent.

## Pas encore branché

- Alliés qui rejoignent une guerre entre nations ; prise de villages entre nations.
- Raids contre une compagnie : ils visent les lieux tenus, et une compagnie n'en tient pas avant ses fondations (colonisation). D'ici là, une guerre contre une compagnie se règle par la paix au bout de 150 jours (comme pour une couronne) ou par une visite qui remonte l'attitude au-dessus de −40.

## Écarté ou remis à plus tard

- Missions religieuses (bloc 144) : pas avant la v1 (décision du 17 décembre). Leur place est prévue : `contacts_epidemie(…, mission)` compte déjà +3 si une mission revient.
- Choix du village pris dans un raid entre nations et fermes brûlées par un raid : temps 2, car ils dépendent de la carte et de la colonisation.
- Textes du journal de l'ancien jeu : réécrits à l'écran du temps 2.

## Choix faits

- Les tirages au hasard sont fournis dans l'ordre de l'ancien jeu ; le tirage du village pris est laissé au temps 2.
- Paix d'usure : l'ancien jeu tire d'abord, puis refuse la paix si l'une des nations est alliée d'une puissance contre l'autre. `chance_paix_usure` ne connaît pas l'alliance ; l'appelant du temps 2 tire, puis teste l'alliance, pour garder l'ordre des tirages.
- Assaut : `bonus_foret(…, assaut)` doit recevoir vrai pour tout assaut, y compris sur le lieu d'indice 0 (l'ancien jeu teste `b.assault != null`).
- Épidémie : une nation sans village ne tire rien. Quand les missions reviendront, l'ancien jeu tire une fois de plus après la vague (une chance sur deux de blâmer la mission, −8 d'attitude) : à ajouter à la suite de `epidemie`.
- Nation « affaiblie » (paix plus facile avec une couronne) : moins de la moitié de ses guerriers de 1607, avec sa propre part de combattants (l'ancien jeu prenait 22 % pour toutes).
- Nouvelles : 30 par camp ; épidémies et guerres entre nations vont aux compagnies qui ont approché l'une des nations.
- `traite_commerce` compte ensemble les traités du joueur et ceux de l'IA (l'ancien jeu les tenait dans deux listes).
