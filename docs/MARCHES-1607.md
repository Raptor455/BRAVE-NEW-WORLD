# V22 · Les marchés du royaume

Dans une campagne de 1607, ouvrir **Conseil → Marchés**, ou utiliser le raccourci depuis **Économie et villes**. Le bandeau du jeu donne le solde courant. Le Conseil chiffre le règlement suivant, y compris les droits, les aides et les effets des pénuries.

## Une saison avec l’Espagne

Le 1er mars, l’Espagne a 900 or. Dans cette partie, la libre circulation laisse prévoir un déficit mensuel de 272 or et 1,2 mois de grains. Passer aux réserves royales porte ces valeurs à 285 or et 1,3 mois. La comparaison se fait avant toute signature. Cliquer sur l’édit choisi l’applique immédiatement, sans frais de changement.

[Économie et villes dans la V21](marches-1607/avant.jpg) · Même pays, même date et même zoom initial dans l’image ci-dessous. La V22 conserve l’écran des impôts et ajoute ce Conseil.

![Le 1er mars 1607, trois politiques comparées à situation égale](marches-1607/Conseil.jpg)

Choisir **Grains → Madrid**. La capitale prévoit 3,5 lots produits pour 7,8 consommés. Elle en achète 3,6 et puise le reste dans ses réserves. Choisir **Moulins** affiche le devis. **Financer** débite les 60 or. **Donner la priorité** augmente le volume transportable et la réserve visée dans cette seule ville. Une nouvelle priorité remplace l’ancienne.

![Madrid avant de financer les moulins](marches-1607/Villes.jpg)

**Échanges prévus → Importations** indique les fournisseurs, la quantité livrée et le prix du lot incluant le transport. Cliquer sur une transaction ouvre la fiche du marché de son pays. Après un mois, comparer ces prévisions avec **Dernier règlement**.

![Importations après la décision d’investir et de privilégier Madrid](marches-1607/Echanges.jpg)

Dans cette partie, après la construction et le passage aux réserves royales, le 2 avril il reste 498 or. En prolongeant le solde prévu de −331 or sur trois mois, il manquerait 495 or. En comptant les arrivages attendus, le trésor atteindrait 852 or. La première estimation mesure le besoin de financement, le jeu plafonne les pertes au montant disponible. Le pointillé estime la valeur des convois déjà en mer aux cours du jour. Les nouveaux départs, changements de prix, retards, pertes et décisions futures peuvent modifier le résultat.

![Trésorerie et flotte de l’argent au jour 31](marches-1607/Tresor.jpg)

Au jour 300, le Conseil prévoit une production de 77,7 lots de grains pour 143,2 nécessaires et des stocks finaux suffisants pour 2,3 mois. Les différences locales comptent. Luxembourg dispose d’une couverture moindre que la moyenne du royaume.

![Prévisions d’hiver et évolution des prix au 1er janvier 1608](marches-1607/Hiver.jpg)

## Règles de simulation

- Les 107 marchés initiaux hors Amériques relèvent de sept puissances. Les quantités sont comptées en dixièmes de lot et les cours en centièmes d’or. La taille, le terrain, les spécialisations locales, les saisons et les variations régionales de rendement déterminent la production. Ces coefficients servent à l’équilibrage du jeu.
- Tous les 30 jours, les vendeurs proposent leurs excédents. Les besoins immédiats passent avant la reconstitution des stocks. Les routes fermées, les sièges et les blocus limitent les débouchés. Deux pays en guerre ne commercent pas entre eux. Le cabotage est modélisé par un coût entre ports ouverts, sans navire supplémentaire sur la carte.
- Les négociants règlent les achats. La Couronne perçoit des droits et peut subventionner les grains. Les foires franches abaissent les droits de sortie et libèrent des stocks à l’exportation. Les réserves royales suspendent les exportations de grains et affectent une partie de la morue et du bois débarqués aux magasins du port. Seul le reliquat est vendu.
- Une pénurie baisse les recettes locales et la cible d’ordre public. Un manque de draps réduit la production destinée aux colonies. Le cours national est une moyenne pondérée par les besoins. Son historique contient au plus douze règlements.
- Un atelier permanent par ville augmente la production de la filière de 55 % dès le prochain règlement. Les moulins coûtent 60 or, la scierie 55 et les tissages 75. L’entretien coûte 1 or par mois. La redevance rapporte 2 or quand la ville est nourrie et libre de siège. L’atelier reste sur place en cas de conquête.
- Les anciennes sauvegardes commencent avec des stocks calculés au premier usage. La consultation ne tire aucun aléa et ne débite rien. En multijoueur, l’hôte valide la décision pour le pays de la connexion. L’invité peut actualiser la fenêtre après la réponse.
- Les puissances dirigées par l’ordinateur participent aux échanges automatiques sous le régime initial de libre circulation. Elles n’arbitrent pas encore entre les édits et les investissements.

## Vérification

Les captures viennent de Chromium en 1600 × 900, caméra de départ inchangée, campagne d’Espagne. La création de la partie utilise la graine 16070301, puis le jeu reprend ses tirages habituels. Les jours 31 et 300 ont été atteints avec la simulation de campagne accélérée, fenêtres intermédiaires fermées et résolution automatique si nécessaire. Les chiffres illustrent une partie particulière.

Contrôles locaux sous Linux avec Node 24.24, Playwright 1.62.1 et Chromium. Les dépendances graphiques étaient disponibles en local.

| Commande | Résultat observé |
| --- | --- |
| `python3 outils/assembler.py` puis `python3 outils/assembler.py --verifier` | Les deux pages concordent avec les sources. |
| `node outils/controle/controle.js seul=marches` | Prévisions sans effet de bord, conservation des stocks, capacité, livraisons, dépenses, sièges, ordre public, sauvegarde et reprise. 24 règlements à frontières fixes, 20 cours du grain distincts pour l’Espagne. |
| `node outils/controle/controle.js seul=1607` | Cinq puissances sur 60 jours et trois minutes de bataille. |
| `node outils/controle/controle.js seul=commerce` | Un an de commerce, comptoir, arrivages et effet des volumes sur les prix. |
| `node outils/controle/deux-monde.js` | Deux navigateurs locaux, édit anglais validé par l’hôte français, registres identiques après 32 jours et commande de l’invité reçue. |
| `node outils/controle/equilibre-empire.js` | Finances initiales, flotte de l’argent et blocus. |
| `node outils/controle/atlantique.js` et `node outils/controle/communautes.js` | Contrôles des échanges transatlantiques et des communautés réussis. |

Les essais locaux ne couvrent ni les sessions réseau à distance ni l’intégralité d’une campagne jusqu’en 1713. Aucun changement de version du lanceur.
