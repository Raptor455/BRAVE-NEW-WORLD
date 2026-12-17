# Règles : IA des couronnes et missions des généraux

Références : `jeu/tests/references/ia.json` (11 règles, 386 cas), produites par `node outils/regles/ia.cjs` (`--verifier` pour contrôler). Règles Godot : `jeu/simulation/ia.gd` (couronnes) et `jeu/simulation/ia_missions.gd` (généraux). Test : `godot --headless --path jeu -s res://tests/lancer.gd -- --seulement=ia`.

Toutes les règles sont pures : elles lisent une **vue** du monde (villes et maîtres, relations, armées et forces, jour, difficulté) et rendent une décision. L'IA ne touche jamais l'état d'un autre domaine : au temps 2, elle envoie les **mêmes commandes que le joueur** (déclarer, marcher, lever, signer).

## 1. Les couronnes (bloc 161)

Chaque mois, pour chaque puissance de l'ordinateur :

1. **Objectif** (`objectif`). Une revendication à la fois. Elle garde la sienne tant qu'une ville reste à prendre. Sinon elle ouvre la première revendication historique de `jeu/donnees/ia/revendications.json` dont l'année est venue (Kalmar 1609, Escaut 1609, Franche-Comté 1610, Scanie 1612, Picardie 1615, Zélande 1621), sauf contre un allié. À défaut, une fois sur 25 par mois après la première année, une puissance 1,4 fois plus forte qu'un voisin en paix depuis un an réclame une ou deux villes frontière à moins de 350 km (revendication « de circonstance »). Celle-ci tombe après cinq ans, ou après deux ans sans accès, si la guerre n'a pas commencé.
2. **Déclaration** (`declarer`). Seulement si la puissance n'est en guerre avec personne, que la paix dure depuis un an sans trêve, que l'objectif est annoncé depuis 90 jours, que le délai contre le joueur est passé (1 440, 720 ou 360 jours selon la difficulté), que la cible n'est pas déjà attaquée par un autre, que les armées suffisent (`pret`) et que la diplomatie ne la retient pas (prudence et chance, fil D).
3. **Armées suffisantes** (`pret`). L'armée de tête doit valoir 1,25 fois la garnison la plus faible des cibles, et l'ensemble de ses armées à moins de 1 500 km 1,1 fois cette garnison plus la moitié des armées de campagne adverses à moins de 500 km. Sans accès par terre ni par mer, pas de guerre.
4. **Buts de guerre** (`buts`, `nb_villes_visees`, `frontiere`). L'attaquant vise ses villes revendiquées, au plus un quart des villes de l'attaqué entre ordinateurs, et contre le joueur 10 %, 20 % ou 30 % de ses villes (2, 4 ou 6 au plus). Jamais la capitale. Le défenseur vise deux villes frontière au plus. Les armées n'assiègent que ces villes et celles qu'on leur a prises.
5. **Paix** (`revue_guerre`, `paix_acceptee`). Chaque mois : buts tenus depuis 30 jours sans perte, ou deux ans de guerre dont un an sans prise, ou cinq ans de guerre, ou un an sans but et six mois sans prise, ou caisse vide en crise après un an. Entre ordinateurs, la paix est signée (chacun garde ce qu'il tient) ; au joueur, elle est proposée pour 30 jours, puis de nouveau quatre mois plus tard. Une trêve de cinq ans suit. L'ordinateur accepte la paix du joueur quand il a ses buts, ou après un an de guerre et six mois sans prise.
6. **Relevé des prises** (`suivre`), tous les cinq jours : journal des villes passées d'une couronne à l'autre, et prises de chaque guerre.

## 2. Les généraux (missions200, V200)

Le joueur confie une mission au général d'une armée (`confier_mission` : défendre, reprendre, rouvrir les lignes, tenir la Seine) et peut la lui retirer (`reprendre_commandement`). Chaque jour, le général choisit sa cible parmi les lieux de la région (`candidats`, `decider`) :

| Priorité | Situation | Raison affichée |
|---|---|---|
| 5 | lieu ami assiégé (sauf mission « reprendre ») | Secourir une garnison assiégée |
| 4 / 3 / 2 | lieu ennemi, fort / passage / autre, si l'armée dépasse la garnison | Reprendre ou investir une place, rétablir le passage, libérer |
| 1 | fort ou passage ami à garder (joueur seulement) | Garder une place forte, un passage |

Score = priorité × 10 000 + 2 000 pour la cible actuelle + 350 pour un fort − distance, − 45 000 (− 80 000 pour l'IA) si une autre armée y va déjà sans être débordée. En mission « rouvrir », les lieux qui coupent le plus de vivres passent d'abord. Le général prend la meilleure des trois premières cibles qu'il peut atteindre.

Les mêmes règles sont **le cerveau des armées de l'ordinateur** : mission « intervenir » dans un rayon de 90 km, seulement vers les forts, les passages et les lieux qui coupent des vivres, quand sa couronne est en guerre.

## Choix faits (temps 1)

- **Données** : la table des revendications est sortie dans `jeu/donnees/ia/revendications.json` (fabriquée par `ia.cjs`), d'où une ligne `!/donnees/ia/` dans `jeu/.gitignore`.
- **Hasard** : les règles ne tirent pas elles-mêmes ; elles reçoivent les tirages (le hasard à graine de la partie au temps 2).
- **Lieux possibles d'une mission** : donnés par la carte (secteur, province, fleuve ou rayon de 90 km), pas par la règle. La recherche de chemin est faite par la marche ; la règle reçoit seulement « pas de chemin » par lieu.
- **Origine absente = France** : reste du pilote normand de V190, gardé pour coller à la référence. Au temps 2, chaque lieu aura une origine.
- **Pas de Vector2** : distances calculées en réels doubles, comme l'ancien jeu.
- **Relation absente = paix** : l'ancien jeu tenait une paire absente pour une guerre (`relOf`, bloc 016). La vue construite au temps 2 listera toutes les guerres et alliances ; une paire oubliée vaudra la paix, ce qui est l'erreur la moins grave.
- **Prises entre couronnes seulement** : `suivre` ignore les villes prises par ou sur une puissance absente de `vue.puissances` (rebelles, petits États).
- **Sans référence** (règles d'une ligne, couvertes par `test_guerre_nouvelle_et_cibles`) : création d'une guerre et de ses buts (`guerre_nouvelle`, `iaGuerre`), attaquant d'une guerre trouvée sans buts (`attaquant`), villes qu'une armée peut assiéger (`cible_permise`, `iaCible`), vieillissement d'un objectif sans accès (`compter_acces`). La trêve de 1 800 jours après la paix est posée par le domaine diplomatie au temps 2 (`TREVE`).
- **Commandes écrites mais pas encore exposées** : `confier_mission` et `reprendre_commandement` sont testées, mais `commandes/ia.gd` ne les déclare qu'au temps 2, quand le registre des armées permettra de refuser une armée inconnue, adverse ou en marche.

## Écarté

- L'ancienne IA à deux camps (blocs 022, 084) et ses guerres au hasard (bloc 021) : abandonnées par l'inventaire.
- La construction de flûtes quand la mer barre la route (`iaChantier`) : attendra le fil MER.
- L'IA coloniale (bloc 125) : plus tard, avec la colonisation.

## Temps 2 (branchement)

Quand D (diplomatie), M (marche), Tr (troupes) et E (économie) seront branchés : `ia.pas()` construit la vue chaque jour, applique `suivre` tous les cinq jours, et chaque mois `objectif`, `declarer`, `revue_guerre` ; les décisions passent par les commandes des autres domaines. `commandes/ia.gd` déclarera alors ses deux commandes, et `confier_mission` vérifiera que l'armée appartient au joueur et qu'elle est à l'arrêt.

## À trancher (Baptiste), avec la recommandation suivie

1. **Levées et budget de l'IA.** Aucune règle de l'ancien jeu n'est à garder (blocs 022 et 084 abandonnés). Recommandé : chaque mois, une couronne de l'ordinateur lève un régiment dans sa ville la plus proche de l'objectif tant qu'elle est sous le plafond de `troupes.plafond_ordinateur`, en guerre ou avec un objectif ouvert, et qu'il lui reste trois mois de solde en caisse après la levée. En paix sans objectif, elle licencie au-delà de la moitié du plafond.
2. **L'IA contre le joueur en mode compagnie.** Le délai et la part de villes visées dépendent du « joueur » attaqué. En mode compagnie, aucune couronne n'est jouée : recommandé de jouer toutes les couronnes en « entre ordinateurs », et de garder les délais par difficulté pour le mode pays.
