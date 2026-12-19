# Commerce : marchandises, comptoirs, convois, zones et routes

Fil V3-COM. Règles pures dans `jeu/simulation/commerce.gd`, test `jeu/tests/test_commerce.gd`, références `jeu/tests/references/commerce.json` (17 règles, 330 cas) tirées par `node outils/regles/commerce.cjs` (`--verifier` pour contrôler). Données : `jeu/donnees/1607/marchandises.json`.

Sources dans l'ancien jeu : blocs 130 (marchandises, aptitude par climat), 131 (moteur : stocks, comptoirs, convois, marché, flotte de l'argent, prises), 153 (Conseil de l'Atlantique, gardé pour le temps 2).

## Ce qui est porté (temps 1)

| Règle | Ancien jeu | Fonction Godot |
|---|---|---|
| Climat d'après la latitude (sans couche de climat) | `comClim` | `climat_par_latitude` |
| Aptitude d'un lieu (Köppen, biome, latitude, port, mine à moins de 160 km) | `comApt` | `aptitude` |
| Production mensuelle d'un lieu d'Amérique | `comProd` | `production` |
| Consommation de produits d'Europe par les colonies (+20 % de revenu si fournie) | `comMonthly` | `besoin` |
| Ateliers d'Europe (stock plafonné à 600 balles) | `comMonthly` | `ateliers` |
| Prix en Europe, marché inondé, humeur | `comPrice`, `comSell` | `prix`, `vendre`, `valeur`, `marche_mensuel` |
| Traite des comptoirs (fourrures au nord, tabac au sud, payée en balles ou en or) | `comTrade`, `comNatRel` | `traite`, `relation_nation` |
| Vitesse des convois (mer, flotte, canots, caravanes ; hiver) | `comSpd` | `vitesse`, `duree` |
| Arrivée en Europe (vente, navire de retour), arrivée en colonie (marge de 35 %) | `comArrive` | `arrivee_europe`, `arrivee_colonie` |
| Péage d'un fort ennemi (le quart, une fois par fort) | `comLand` | `passer_fort` |
| Tempête (35 %, 20 % pour la flotte, une fois par voyage) | `comSea` | `tempete` |
| Flotte de l'argent (mars et août, argent abstrait sans mine, flotte de 1607 déjà en mer, blocus) | `comFlota`, `comFlotaP` | `flotte_argent`, `prise_flotte` |

Tous les cas sont en mode `code` : le texte d'origine a tourné sous Node.

## Convois : seule l'arrivée compte

Décision du 12 décembre. Dans l'ancien jeu, un convoi avançait chaque jour sur la carte et pouvait être pris à tout moment. Dans Godot, un convoi est un enregistrement de nombres et de textes : puissance, genre, départ, arrivée, cargaison, jour de départ et jour d'arrivée (`duree` : km ÷ vitesse, arrondi au jour supérieur, calculé au départ). Tout se règle le jour de l'arrivée : propriétaire du port, traité en vigueur, blocus, et les risques du trajet (escadres ennemies, corsaires, tempête, forts sur la piste) tirés une fois avec `monde.hasard`. Le danger d'un trajet viendra du domaine `mer` (temps 2).

## Zones et routes commerciales (modèle nouveau, à valider)

Décision du 16 décembre : des zones et des routes à la manière d'EU4, qui évoluent avec les colonies, et des routes qu'on peut créer. Proposition, déjà codée en règles pures :

- **Zone** : un centre (km), un rayon, une liste de zones d'aval. Un lieu appartient à la zone la plus proche qui le couvre (`zone_de`). La valeur d'une zone est la valeur en Europe de ce que ses lieux produisent et de la traite de ses comptoirs.
- **Routes** : la valeur coule d'amont en aval jusqu'aux zones d'Europe (`flux`), sans boucle (`ordre_zones`). Ouvrir une route est une commande ; elle est refusée si elle crée une boucle (`route_possible`).
- **Pouvoir commercial** : dans chaque zone, chaque puissance (ou compagnie) a un pouvoir (comptoirs, ports, navires marchands). Sa part de la valeur est proportionnelle. Hors d'Europe, elle la **collecte** sur place à moitié, ou la **dirige** vers une zone d'aval de son choix (+5 % par étape). En Europe, chacun collecte sa part entière. Une zone où personne n'a de pouvoir laisse tout descendre, partagé entre ses routes, sans bonus.
- **Évolution** : une colonie hors de toute zone qui devient un bourg fonde une zone nouvelle, reliée à la zone la plus proche vers l'Europe. Les zones se déplacent avec leurs centres de commerce (temps 2).

Zones de départ proposées en 1607 : Saint-Laurent, Terre-Neuve, Chesapeake, Floride, Caraïbes, Nouvelle-Espagne, Terre ferme (Carthagène), Pérou, Brésil, Rio de la Plata, Guinée (comptoirs d'Afrique de l'Ouest, à la place que leur donne la carte), et en Europe : Séville, Lisbonne, Biscaye, Manche, Amsterdam, Baltique.

**Lien avec la mer** (décision de Baptiste du 17 décembre : flottes libres, routes maritimes entre ports) : une route commerciale relie deux zones et ne porte que la valeur ; une route maritime (domaine `mer`) relie deux ports, avec son tracé, sa durée et ses dangers. Un convoi de commerce suit une route maritime ; ouvrir une route commerciale demande qu'une route maritime relie un port de chacune des deux zones.

**Recommandation** : garder ce modèle, et faire passer la vente des convois par lui au temps 2 (la vente en Europe garde les prix et le marché inondé du bloc 131 ; le pouvoir commercial décide qui touche quoi). Le fil continue sur cette recommandation.

## Choix faits

- Les ventes, péages et marges gardent l'arrondi au dixième de l'ancien jeu (`dixieme`), les stocks au centième (`ajouter`).
- La traite traite toutes les puissances en un appel (un village voisin de plusieurs comptoirs partage sa traite, comme dans l'ancien jeu). Elle change des trésors passés en paramètre ; le temps 2 passera par l'économie.
- Le marché tire un nombre par marchandise, dans l'ordre de `VENDUES`, avec `monde.hasard`.
- Flotte de 1607 : déjà à 55 % du trajet (l'ancien jeu arrondissait en km, l'écart est de moins d'un km).

## Écarté ou reporté

- Prises en mer jour par jour (escadres, pirates, embuscades sur les pistes) : remplacées par le tirage à l'arrivée, avec le domaine `mer`.
- IA qui fonde ses comptoirs (`comAI`) : au domaine `ia`.
- Réserves des marchés (`marches22.debarquer`, bloc 169) et Conseil de l'Atlantique (bloc 153) : temps 2, avec le mode pays.
- Pirates de l'Atlantique : données déjà dans `marchandises.json`, règles avec `mer`.
- Gardes laissées à l'appelant du temps 2 : pas de nouvelle flotte de l'argent tant qu'une est en mer ; la flotte ne ramène pas de balles ; pas de navire de retour si la colonie d'origine a changé de propriétaire.

## À trancher par Baptiste

1. Le modèle de zones ci-dessus (collecter à moitié ou diriger avec +5 %) convient-il ? Proposé : oui.
2. Une compagnie a-t-elle un pouvoir commercial comme une couronne ? Proposé : oui, par ses comptoirs et ses navires, ce qui en fait une voie de jeu pour le mode compagnie.

## Temps 2 : branché dans la partie

État dans `monde.etat["commerce"]` : marché d'Europe, stocks des lieux d'Amérique, entrepôts d'Europe, comptoirs, convois, colonies fournies, recettes des douze derniers mois, flotte de l'argent, relations de traite, avis.

- Chaque mois : marché (un tirage par marchandise), ateliers d'Europe, production et consommation des colonies (climat d'après la latitude, mines d'argent à moins de 160 km), traite des comptoirs, expéditions (l'intérieur vers son port en canots ou caravanes, les ports vers le plus grand port d'Europe de la puissance, cale de 400), flotte de l'argent en mars et en août.
- Chaque jour : arrivées. Seule l'arrivée compte : la durée est fixée au départ (`Mer.duree_route` sur une route maritime établie, `Mer.route_maritime`, avec les vents du mois pris au premier jour du mois, sinon 1,3 × la ligne droite ; les douze mois des routes des ports coloniaux vers leur port d'Europe sont calculés au chargement (le chargement d'une partie passe à environ 1,9 s)), la perte est tirée à l'arrivée (`Mer.interception` avec le camp du convoi, quand la mer l'offre, sinon aucune). L'or des ventes passe par `Economie.encaisser`, celui de la traite par `Economie.payer`.
- La flotte du printemps 1607 est en mer dès le premier jour, à 55 % du trajet.
- Commande `commerce_comptoir {lieu}` : 80 or, dans un lieu d'Amérique qu'on tient.
- Lu par l'affichage : `Commerce.vue(monde, camp)` (recettes de l'année, convois en mer, comptoirs, entrepôt), `convois`, `avis`, `fournie`.

Recalage pour la carte de 1607 (205 lieux d'Amérique, bien plus que l'ancienne carte) : production des colonies × 0,4 (`PRODUCTION_1607`) et volume de saturation du marché × 6 (`SATURATION_1607`, rangé dans `marche.saturation`). Sans lui, le sucre tombait à 23 % de son prix en un an et le commerce espagnol montait à 11 600 or par an.

Mesure après recalage (graine 3, sans joueur) : Espagne +3 900 or de commerce la première année, puis ~5 300 par an (pour ~15 400 de revenu ordinaire), Portugal ~600 ; au bout de trois ans, toutes les marchandises restent au-dessus de 70 % de leur prix de base (sucre 72 %, tabac 71 %). Le commerce coûte moins de 0,3 s par an de jeu.

Pas encore branché : +20 % de revenu des colonies fournies (`fournie`, à lire par l'économie), relations de traite tenues par le domaine « nations » (ici une relation 0 par défaut), péage des forts et prises sur les pistes (colonisation), blocus, zones et routes commerciales (temps 3, avec les routes maritimes).

## Parité V250 (chantier X1)

- **Recettes par produit** : chaque vente en Europe est rangée par marchandise, au prorata de sa valeur au prix du jour de l'arrivée ; les marges sur les produits d'Europe livrés aux colonies vont sous « manuf ». Douze mois glissants (`produits`, `produits_an`), lus par `recettes_par_produit`.
- **Expédier seul / maintenant** (bloc 132, `data-cmoff`, `data-cmexp`) : `commerce_expedier_seul {lieu, seul}` arrête ou reprend l'envoi mensuel d'un port (`manuels`) ; `commerce_expedier {lieu}` charge tout de suite le magasin d'un port, sans seuil, refusé par les glaces (hiver au nord de 45°), un navire déjà en route ou un magasin vide.
- **Lectures pour l'écran** : `ports(monde, camp)` (valeur du magasin, envoi seul, refus) et `flotte(monde)` (flotte de l'argent en mer, retenue, arrivées et pertes).
- **Traite** (bloc 141) : les villages d'une nation en guerre contre le camp ne commercent plus avec son comptoir ; les achats sont multipliés par `Nations.traite_de` (traité, monopole, population restante).
- Les commandes de commerce partent au nom de la couronne que tient le joueur (`commandes/commerce/commun.gd`).
- **Convoi de l'Atlantique** (bloc 153, `simulation/atlantique.gd`) : `commerce_affreter {vers, mission, escorte}` envoie douze balles de produits d'Europe du port d'Europe de la couronne le plus proche vers un de ses ports d'Amérique. Devis : 26 (Greniers), 38 (Ateliers) ou 32 or (Foire), + 2 or par balle qui manque à l'entrepôt, + 18 or pour trois vaisseaux d'escorte. Refus : port assiégé, glaces, expédition déjà en route, un départ par port tous les 90 jours, Foire sans nation voisine liée par un traité de commerce, trésor. À l'arrivée (seule l'arrivée compte, pertes en mer comprises) : Greniers = 4 vivres par balle aux villages en paix à 180 km, les plus fragiles d'abord (jusqu'à 5 mois de besoin, la disette cesse si le manque est couvert) ; Ateliers = +12 points de croissance pendant 10 jours par balle pour les villages à 180 km ; Foire = 1 point de réputation commune par 6 balles. Port assiégé ou pris par les glaces : 30 jours au large, puis la cargaison est perdue. Les balles restantes vont au magasin du port.
- **Alertes** de l'écran : débarquement suspendu (jours avant la perte) et villages en disette.
