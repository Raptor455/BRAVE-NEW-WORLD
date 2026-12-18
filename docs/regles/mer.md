# Règles de la mer : flottes, vents, traversées

Références : `jeu/tests/references/mer.json` (20 règles, 369 cas), produites par `node outils/regles/mer.cjs`.
Règles portées : `jeu/simulation/mer_regles.gd` (fonctions pures). Test : `jeu/tests/test_mer.gd`.
Sources : blocs `019-flottes`, `019b-navigation-hauturiere`, `064-naval-vivant` (tempêtes), `065-naval-logistique`, `066-naval-flotte`, `152-amiraute`.

## Ce que la règle calcule

Une flotte est un groupe de navires de cinq types (vaisseau de ligne, galion, frégate, sloop, flûte). Elle va à l'allure de son navire le plus lent, poussée ou freinée par les vents dominants du mois et par les courants. Au large, elle vit sur sa cale ; le long des côtes, elle fait aiguade. Les tempêtes, les ouragans et les escadres ennemies lui coûtent des navires. Elle porte des troupes, bloque un port ou fait la course.

## 1. Navires (règle `types`)

| Type | Coût | Chantier (j) | Entretien/j | Places | Guerre | Rôle |
|---|---|---|---|---|---|---|
| vaisseau de ligne | 12 | 60 | 0,45 | 0 | oui | lourd |
| galion | 8 | 40 | 0,30 | 0,25 | oui | lourd |
| frégate | 5 | 25 | 0,20 | 0 | oui | léger |
| sloop | 2 | 10 | 0,08 | 0 | oui | léger |
| flûte | 3 | 12 | 0,05 | 1 | non | charge |

Table `SHIP` du bloc 019, relevée dans la règle `types` des références. Les fonctions reçoivent la table en paramètre ; au temps 2, elle viendra du fichier de données des navires (extracteur du fil E).

## 2. Vents dominants, courants, mauvais temps

- **Vent** (`vent`) : par latitude et par mois, les ceintures montent vers le nord l'été boréal. Calmes équatoriaux, alizés, latitudes des chevaux, vents d'ouest, vents polaires ; alizé portugais de mai à septembre le long de l'Ibérie. Rend la direction (unitaire), la force (0 à 1) et le nom de la zone.
- **Allure** (`allure`) : voilier carré. Vent arrière + 22 % × force/0,8, vent debout − 40 % ; dans les calmes (force < 0,5) la vitesse tombe jusqu'à 42 % ; le courant s'ajoute selon le cap. Au moins 0,25.
- **Courants** (`courant`) : Gulf Stream, Canaries, équatorial nord, Labrador, équatorial sud, Brésil ; force qui décroît jusqu'au bord du courant (130 à 300 km de large).
- **Multiplicateur au point** (`multiplicateur`) : allure × (sur la côte, l'effet du vent est réduit de 40 %) × 0,8 en zone d'ouragan (août à octobre, Caraïbes et golfe du Mexique) × 0,9 en zone de tempête d'hiver (novembre à février, Atlantique nord).

## 3. Allure d'une flotte et traversée

```
ratio        = racine(vitesse du plus lent / moyenne des cinq types), entre 0,85 et 1,15
allure (km/j)= 135 × ratio × multiplicateur × saison × (0,85 en cabotage le long des côtes)
saison       = hiver 0,85 ; automne 0,93 ; sinon 1
```

La **prévision de l'amirauté** (`traversee`, bloc 152) suit le tracé par pas de 18 km, avec le vent du mois où la flotte se trouve à chaque pas. Elle rend la distance, les jours (arrondis au-dessus), les jours au large et les jours en zone de mauvais temps. Ordres de grandeur : Brest–Antilles 57 à 62 jours, Antilles–Brest 62 à 83, Honfleur–Québec 63 à 76 (5 à 11 semaines, comme l'ancien jeu).

## 4. Charge, entretien, chaloupes

- Places (`capacite`) : partie entière de la somme des places ; une flûte = 1 place, un galion = 0,25. Un régiment d'infanterie prend 1 place, de cavalerie 2, d'artillerie 3 (`PLACE`, blocs 019 et 092).
- Entretien (`entretien`) : somme des entretiens, moitié à l'abri du port.
- Embarquement : 0,35 j + 0,03 j par régiment ; débarquement : 0,45 j + 0,03 j par régiment. Flotte et armée immobiles pendant ce temps.

## 5. Une journée en mer (`journee`, formule)

| Où | Eau (8 j) | Cale (100 j) | Vivres (20 j) |
|---|---|---|---|
| Port ami | pleine | pleine | pleins |
| Au large, cale non vide | pleine | − 1 | pleins (− 1 le jour où la cale se vide) |
| Au large, cale vide | − 1 ; sous 0, 4 % des navires perdus par jour | 0 | − 1 |
| Côte | pleine (− 1 si l'ennemi tient la côte) | inchangée | + 2 si côte amie, sinon − 1 |

Sans vivres : 1,5 % des navires perdus les jours pairs.

## 6. Coups de mer, convois, course, blocus (formules)

- **Tempêtes visibles** (bloc 064, qui a remplacé les tirages quotidiens du bloc 019) : chaque jour, une tempête naît dans une zone de mer avec 16 % de chances en hiver, 8 % en automne, 4 % au printemps, 1,5 % en été (quatre au plus). Rayon 35 à 80 km, dérive de 15 à 55 km/j vers l'est, 3 à 7 jours. Une flotte prise dedans est frappée avec 25 % de chances le long des côtes, 45 % au large, et perd 6 % + tirage × 16 % de ses navires. On peut donc les voir venir et les éviter.
- Zone d'ouragan : 3,5 % par jour, perte 8 % + tirage × 20 %. Zone de tempête d'hiver : 2 %, perte 5 % + tirage × 12 %.
- Convoi exposé (règle du bloc 019, éteinte par le bloc 064 au profit des pirates et des escadres en chasse ; reprise en attendant la bataille navale) si navires de guerre × 4 < navires de charge. Chassé par une escadre ennemie de la zone (8 navires de guerre au moins) : 30 % par jour sans escorte, 12 % avec, × 0,6 si l'ennemi ne patrouille pas. Perte des navires de charge : 25 % + tirage × 35 %, avec les troupes à bord.
- Course (5 navires de guerre au moins, à 30 km d'une ville ennemie) : 2 + arrondi(guerre / 10) or par jour ; la ville perd 40 % de revenu pendant 45 jours.
- Blocus (5 navires de guerre au moins, à 20 km du port) : revenu = arrondi((revenu − 2) × 0,5), puis × 0,6 si les côtes sont aussi pillées. Brisé si la flotte du port compte plus de navires de guerre. Forceurs : tentative 15 % par jour (30 % pendant un siège), pris avec 35 % + bloqueurs / 40 (× 0,6 dans la tempête), au plus 92 %.

## Choix faits (petits, réversibles)

- **Vent et courant au point exact.** L'ancien jeu les lisait sur une grille de 96 km. Les références appliquent la même formule au point (mode `formule`).
- **Pertes sans biais.** L'ancien `sink` arrondissait puis ajoutait le navire du tirage : un demi-navire de trop en moyenne par type. Godot garde la partie entière et ajoute un navire si le tirage tombe sous la décimale. Le test vérifie que la perte ne dépasse jamais l'ancienne.
- **Convois traqués par tirage.** Éteints dans l'ancien jeu par les pirates et les combats du bloc 064 ; repris tant qu'il n'y a pas de bataille navale (vague 4), pour que l'escorte compte.
- **Une seule règle pour l'IA et le joueur.** L'ancien jeu faisait manger l'IA à demi-ration et ne la privait d'aiguade qu'au joueur.
- **Calendrier.** `mois_du_jour` reprend l'année de 360 jours du bloc 016 ; au temps 2, le mois viendra de `temps.gd`.

## Écarté

- Les **pirates** du bloc 064 (bandes, repaires, chasse) : à reprendre avec la bataille navale.
- Le **vent tournant au hasard** du bloc 066 (en plus des vents dominants) : une seule règle de vent.
- Les **amiraux à traits et l'expérience des équipages** (066) : reviendront avec la bataille navale (vague 4).
- **Vigies détachées, brûlots, descentes, marchandises antiques** (066) : hors du brief (patrouille et course seulement).
- Le **routage sur grille fine et large** (019, 019b) : la carte Godot passe par un graphe (voir « À trancher »).
- **Achat de vivres en port neutre, corvée d'eau au mouillage** : demandent la géographie fine ; au temps 2 si besoin.

## Décidé par Baptiste (17 décembre 2026)

1. **Déplacement libre, routes maritimes en plus.** Les flottes vont où on clique sur la mer, comme les armées sur terre, à la façon d'une campagne de Total War. Le joueur peut en plus établir des **routes maritimes** entre deux ports (lignes régulières, commerce, convois). Le temps 2 trace donc les trajets sur un masque terre/mer (comme la grille de l'ancien jeu, en plus léger), avec le coût de chaque pas selon les vents du mois : la volta do mar et le retour par le Gulf Stream restent. Les 28 tronçons de mer de `routes.json` servent de routes établies de départ.
2. **Ce que porte une flûte** : une place = un régiment, ou un groupe de colons, ou 40 charges de marchandises.
3. **Convois de marchandises** : « seule l'arrivée compte » (décision du 12 décembre). Le risque de convoi ci-dessus s'applique, et seule la cargaison arrivée est payée.

## Temps 2 : la mer dans la partie

- **Grille de mer** : `jeu/donnees/1607/mer.json` (41 Ko), fabriquée par `python3 outils/donnees/mer.py` depuis `carte/monde/climat6.png` (`--verifier` pour contrôler). Cases de 12 km, en mer si la terre y couvre moins de la moitié ; détroits et estuaires ouverts à la main (Gibraltar, Pas de Calais, Sund, Saint-Laurent jusqu'à Québec, Tage, Guadalquivir…) ; seul le bassin relié à l'Atlantique est gardé. Chaque port a son mouillage, la case de mer la plus proche (à 160 km au plus). Sans mouillage : les ports de fleuve de l'intérieur (Asunción, Montréal, Grands Lacs…) et l'Adriatique, hors de la carte.
- **Trajet** (`mer_grille.gd`) : A* sur 8 voisins, heuristique gonflée (× 2) pour rester rapide, puis lissage en lignes droites. Environ 0,1 s pour une traversée de l'Atlantique ; plusieurs secondes vers le Pacifique par le cap Horn (gardé en cache).
- **Flottes** (`mer.gd`, `monde.etat.mer`) : les neuf flottes de 1607 (`puissances.json`) mouillent à leur port. Ordre `mer_naviguer` vers un port ou un point en mer : la flotte avance à chaque pas (1/64 de jour) à l'allure de la règle (vent du mois au point, courant, saison, cabotage). La prévision de l'amirauté (`apercu`) et le trajet réel concordent à quelques jours près.
- **Chaque jour** : eau, cale et vivres (`journee`) ; tempêtes visibles qui naissent dans une des 27 zones de mer, dérivent et frappent ; ouragans et tempêtes d'hiver au large. Les navires perdus emportent la même part des troupes à bord.
- **Troupes** : `mer_embarquer` (armée au port où mouille la flotte, places libres suffisantes), `mer_debarquer` (au port, ou au lieu le plus proche à moins de 60 km : la plage). Chaloupes : la flotte attend 0,35 j + 0,03 j par régiment. À bord, l'armée suit la flotte (`Marche.position`), ne marche pas et ne rencontre personne.
- **Routes maritimes établies** : `mer_etablir_route` entre deux ports ; les liaisons de `lieux.json` sont établies au départ. Provisoire : routes communes à tous, sans coût ni condition de possession (à régler avec le commerce et l'écran Marine).
- **Contrat avec le commerce** : `Mer.duree_route(monde, a, b, navires, jour)`, `Mer.interception(monde, a, b, escorte, charge, jour, tirage, camp)`, `Mer.route_maritime(monde, a, b)`.
- **Reste à faire** : affichage des flottes et de l'écran Marine ; blocus, course et patrouille en ordres ; IA des flottes ; chantiers navals ; coût du vent dans le choix du trajet (volta do mar).
