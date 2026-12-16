# Atlas européen · V240

Le catalogue prolonge les 551 lieux de la V220. Il contient 46 villes principales déjà jouées en 1607, 230 nouvelles localités secondaires, dont 84 places fortes et 43 passages. Les 256 chaînes de voisinage représentent 259 segments. Chaque province comporte une ville principale et cinq localités secondaires.

| Secteur du scénario | Provinces | Sites secondaires |
|---|---:|---:|
| Angleterre | 7 | 35 |
| Espagne | 8 | 40 |
| Portugal | 3 | 15 |
| Provinces-Unies | 3 | 15 |
| Suède | 3 | 15 |
| Danemark | 3 | 15 |
| Saint-Empire | 7 | 35 |
| Pologne | 2 | 10 |
| Savoie | 2 | 10 |
| Venise | 2 | 10 |
| Cantons suisses | 2 | 10 |
| États pontificaux | 2 | 10 |
| Toscane | 2 | 10 |

## Lecture

En Tamise, Londres relie Kingston à Hampton et Windsor. Si le passage de Kingston ferme, les deux localités en aval n'ont plus de liaison. La branche vers Greenwich et Romford reste indépendante.

Les villes principales reprennent les identifiants, positions et détenteurs de départ de `src/campagne/110-lieux-1607.part`. Les regroupements suivent les puissances de la simulation, y compris les territoires neutres. La présence dans l’atlas ne rend pas une faction sélectionnable. Il s'agit d'une sélection de bassins européens du scénario. L'Écosse et l'Irlande relèvent par exemple du secteur anglais, le Brabant et la Flandre du secteur espagnol.

Les coordonnées secondaires sont approximatives. Les provinces sont des secteurs de jeu, les produits des profils régionaux et les niveaux de fort des choix d'équilibrage. Les liens schématiques représentent le voisinage entre lieux. Ils ne garantissent ni une route terrestre franchissable ni une autorisation de marche. Les bassins séparés comme Dublin, Oslo ou Riga possèdent leur propre centre et ne dépendent pas d'une liaison fictive à la capitale.

## Vérifications du catalogue

En profil isolé, la simulation a vérifié la présence et le détenteur initial de chacun des 46 chefs et la présence de terre aux coordonnées des 230 secondaires. Le contrôle de graphe vérifie les identifiants, la séparation des puissances et le rattachement de chaque secondaire à sa ville principale.
## Jouer et vérifier

Le bouton **Pays** dans la barre de carte ouvre les quatorze secteurs de l’atlas. Choisir un pays y centre la caméra. Le choix de la Couronne se fait au départ de campagne. Dans ce scénario, les quatre couronnes supplémentaires jouables avec le réseau sont l’Angleterre, l’Espagne, le Portugal et les Provinces-Unies. Les neuf autres secteurs utilisent les règles de souveraineté de la campagne et ne sont pas proposés comme départs.

Les missions W de défense, reconquête et réouverture portent sur les provinces de la couronne choisie. Les alertes de **Fronts** suivent ce même pays. Le bouton **Front** sur une fiche donne accès à la stabilité, à l’indice de population et aux secours de 15 or. Un réseau n’emprunte pas le territoire d’une autre couronne. Les routes de marche restent soumises au relief et à la diplomatie. Les règles détaillées des indices figurent dans [la fiche V230](FRONTS230.md).

Le marqueur d’Abrantes est placé à −8,18° de longitude pour utiliser l’accès praticable au passage du Tage. Les points d’arrivée sont approximatifs. Dans l’exercice de validation, la France occupe Kingston le 1er mars. Une partie normale commence en paix.

Le parcours Godot isolé s’exécute avec `.\bnw.cmd test lot --fichiers prototypes/campagne31/outils/essai_240.gd`. Dans l’environnement isolé du Studio, `node valider-europe240.cjs --trajets` contrôle les 105 aperçus de marche des quatre nouvelles couronnes jouables et les missions. Chaque marche est testée depuis au moins un général du pays concerné. Ce contrôle ne fait pas avancer chaque armée jusqu’à destination.
