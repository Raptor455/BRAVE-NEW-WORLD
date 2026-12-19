# Marchés de 1607 (mode pays)

Cahier du fil V3-CO. Références : `jeu/tests/references/marches.json` (5 règles, 82 cas), produites par `node outils/regles/marches.cjs`, qui exécute tel quel le bloc `169-marches-1607` (`marches22`) sur de petits mondes. Règles : `jeu/simulation/couronne_marches.gd`. Test : `jeu/tests/test_marches.gd`.

## Ce que font les marchés

Trois biens : **grains**, **bois**, **draps**. Un lot est compté en dixièmes entiers, un prix en centièmes d'or par lot. Chaque mois, chaque ville d'Europe produit et consomme. Les villes en excès vendent à celles qui manquent, par les routes et par cabotage entre ports ouverts. Le manque coûte de l'ordre public et du revenu. La couronne choisit un **édit**, peut donner la **priorité** à une ville et y bâtir un **atelier**. L'édit est la quatrième décision du gouvernement (adoptée par Baptiste le 17 décembre).

Le calcul rend un nouveau registre sans débit ni tirage : on peut chiffrer un édit avant de le signer.

## 1. Besoins, profil et ouverture

| Taille | Grains | Bois | Draps |
|---|---|---|---|
| Village | 20 | 9 | 8 |
| Bourg | 32 | 14 | 13 |
| Ville | 50 | 21 | 21 |
| Capitale | 78 | 33 | 34 |

Un port demande 5 lots de bois de plus. En hiver, le bois demandé est multiplié par 1,27.

Le **profil** dépend du lieu et de sa puissance d'origine (il reste après une conquête) : les petites villes font plus de grains, les grandes plus de draps ; la forêt et la montagne donnent du bois et moins de grains ; le nord (au-delà de 54°) et le sec (en deçà de 37°) changent les rendements. France ×1,29 et Danemark ×1,26 en grains, Provinces-Unies ×0,65 ; Suède ×1,48 en bois ; Angleterre, Provinces-Unies et villes drapières de Flandre ×1,52 en draps. Le stock d'ouverture vaut le besoin × (0,41 + 0,9 × profil), borné entre 0,8 et 2,35.

## 2. Prix

```
prix = arrondi(base × borne(1,68 / (0,57 + stock / besoin) + manque / besoin, 0,52, 2,65))
base : grains 200, bois 150, draps 340
```

## 3. Production du mois

```
production = arrondi(besoin × profil × saison × atelier × marché × siège ou blocus)
grains : printemps 0,76, été 1,20, automne 1,55, hiver 0,49, × aléa du trimestre (0,55 à 1,23)
bois   : × 1,17 en hiver ; draps : × (1 + 0,09 × niveau du marché)
atelier achevé sur ce bien : × 1,55 ; siège : × 0,18 ; blocus par un autre : × 0,80
```

L'aléa est un bruit de valeur sur la longitude et la latitude, le même pour les terroirs voisins pendant trois clôtures. Il ne consomme aucun tirage de la partie.

## 4. Le règlement

- **Cible** d'une ville : un mois de grains et 0,82 mois du reste ; deux mois de grains sous les réserves royales ; un demi-mois sous les foires franches ; +0,8 mois pour la ville prioritaire.
- **Capacité** d'achat et de vente : besoin × (0,46 + 0,16 × marché + 0,1 + 0,14 × port aménagé pour un port ouvert + 0,32 si prioritaire + 0,18 sous les foires).
- **Réseau** : routes (pistes × 1,4) et cabotage entre ports ouverts (110 + 0,57 × distance). Ni siège, ni guerre, ni route fermée. On ne traverse que les villes du vendeur ou de l'acheteur.
- **Ordre** : d'abord les besoins du mois, puis les réserves, la ville la plus démunie en premier (la priorité royale départage). Chaque acheteur prend la meilleure offre : coût du vendeur × (1 + distance / 3 000 jusqu'à 0,6 + 0,14 à l'étranger, 0,04 entre alliés). Sous les foires franches, les offres étrangères sont préférées (× 0,83). Sous les réserves royales, pas de blé vendu à l'étranger et un achat ne dépasse pas 1,38 fois le prix local.
- **Droits** : le pays vendeur touche 16 % de la vente (10 % sous les foires), l'acheteur 4 %. Sous les réserves royales, la couronne paie 32 % des achats de grains.
- **Clôture** : on garde au plus 4 mois de stock (6 de grains avec des greniers), le reste se perd. Le manque coûte à la ville `12 × manque de grains + 4 × bois + 2 × draps` (en part du besoin) d'ordre public, et `22, 9, 7` % de son revenu. Un atelier achevé coûte 1 or par mois et rapporte 2 or si la ville a eu ses grains.

## 5. Décisions

| Ordre | Effet |
|---|---|
| Édit | Libre circulation, réserves royales ou foires franches |
| Priorité | Une ville de la couronne ; un second ordre la retire |
| Atelier | Moulins (60 or), scierie (55), tissages (75) ; achevé à la clôture suivante ; un seul chantier par ville ; pas en ville assiégée |

## Branchement dans la partie (fil G1, décembre 2026)

- Le domaine « couronne » règle les marchés à chaque clôture de mois (`Couronne.cloture_du_mois`), pour les sept couronnes, avec le jour `30 × mois`. Le registre est gardé dans `monde.etat.couronne.marches` et passe dans la sauvegarde ; l'édit, la priorité et les chantiers y restent d'un mois à l'autre.
- Droits et redevances entrent au trésor, aides et entretien des ateliers en sortent, le jour même mais après la clôture de l'économie : un trésor vidé par la solde est payé avant d'encaisser les droits (l'ancien jeu les comptait dans le même revenu, avant la solde impayée). Écart d'ordre, de quelques écus par mois.
- Faim des villes (bloc 173, `interieur`) : +1 par mois de manque de grains ou de siège, −2 sinon, de 0 à 6 ; les villes qui ont faim font les `disettes` du royaume (stabilité visée). Secours et lazarets ne sont pas encore portés.
- Cols et routes de montagne fermés par la neige (même règle que la marche, `troncon_ferme`) coupent le commerce par terre ce mois-là.
- La pénurie d'une ville (ordre et perte de revenu) est lue par l'économie : elle baisse la cible d'ordre public et le revenu de la ville. L'économie clôt avant la couronne : l'effet porte sur le mois suivant (l'ancien jeu réglait les marchés juste avant les revenus).
- Commande `decider_marche {puissance, ordre}` ; `Couronne.projet_des_marches(monde, puissance, ordre)` chiffre la prochaine clôture à blanc, sans rien écrire (comparaison des édits).
- Villes : lieux de `lieux.json` en Europe tenus par une des sept couronnes ; liaisons : tronçons de `routes.json` entre deux de ces villes. Terrain inconnu de la carte en un point : plaine. Ni marché, ni port aménagé, ni greniers bâtis, ni blocus tant que ces domaines ne les tiennent pas.
- Le réseau des distances (le plus long du calcul) est gardé tant que maîtres, sièges, blocus et guerres ne changent pas : une clôture coûte alors environ 25 ms au lieu de 110.

- Traités de la cour (bloc 171, `cours23`), passés au calcul dans `relations.traites` : un accord commercial ramène les frais entre les deux pays à 2 %, rend l'offre 10 % plus attrayante, divise par deux les droits du vendeur (2 % pour l'acheteur). Les livraisons promises (t.b livre `lots` dixièmes du bien à t.a) sont servies dans une phase à elles, après les besoins vitaux et avant les réserves ordinaires, sans plafond de prix. Le registre garde `contrats {"a|b": dixièmes livrés}`, recopié chaque mois dans le traité (`livre`). Un traité échu ne livre plus. Références : 5 cas de traités dans `mois_de_marche`.
- La diplomatie lit les échanges du registre (flux lissés ×0,67 par mois) pour la dépendance et l'exposition, et le marché de la cour sollicitée pour juger une demande de livraisons. Une cour de l'ordinateur en pénurie demande des livraisons à un pays qui a du surplus.

## Pas encore porté

- **Population civile** (bloc 173, `facteurs`) : les besoins et la production suivront la population quand les villes auront leur registre.
- **Débarquement de morue et de bois sous les réserves royales** (`debarquer`) : avec le commerce maritime (fil COM).
- **Prévision du trésor** (`compte`) : avec l'écran Gouvernement.

## Choix faits

- Les ordres refusés rendent une raison en clair (l'ancien jeu rendait seulement « non »).
- Les relations (guerres, alliances, embargos), les liaisons et les coordonnées sont données au calcul : il ne lit aucun autre domaine. Les embargos du bloc 171 coupent le commerce comme la guerre ; les références ne les couvrent pas (pas d'embargo dans les petits mondes).
- Les villes se donnent dans l'ordre fixe des lieux : comme l'ordre de l'ancienne carte, il départage les égalités entre acheteurs, offres et trajets.
- Un col, une ville d'Amérique et une couronne sans marché sont refusés par la règle elle-même ; une partie finie est à la charge de l'appelant.
- Fidélité : la distance de cabotage se calcule par `sqrt(dx² + dy²)` et l'arrondi par `plancher(x + 0,5)`. `Math.hypot` et `Math.round` peuvent différer d'un dernier chiffre binaire ; l'effet ne se voit que sur une offre qui tombe pile sur une demi-unité. Aucun des 82 cas ne le montre.
