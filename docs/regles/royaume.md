# Règles du royaume (mode pays) : habitants, succession, fronde

Cahier du fil T8 (rattrapage de la V250, lignes FE-57, FE-61, FE-62, FE-69 et FE-71 de la grille). L'outre-mer (FE-59 : institution, contestation, foire franche, soulèvement, sécession) est déjà porté par le chantier X1 dans `jeu/simulation/possessions.gd`. Références : `jeu/tests/references/royaume.json`, produites par `node outils/regles/royaume.cjs`, qui exécute tel quel le gouvernement de 1607 (bloc `173-gouvernement-1607`, `conseil30`). Règles : `jeu/simulation/couronne_provinces.gd` (habitants), `couronne_maison.gd` (succession et fronde), `couronne_tresor.gd` (emprunt, fiscalité locale). L'intendance du trésor vient de la V250 Godot (`jeu/outils/intendance113.cjs`), évaluée telle quelle. Branchement : `jeu/simulation/couronne.gd`. Tests : `jeu/tests/test_royaume.gd` (cas de référence), `test_royaume_partie.gd` (dans la partie).

## Fiche civile d'une ville

Chaque ville d'Europe d'une des sept couronnes a une fiche, refaite à chaque clôture du mois (après les marchés) : habitants, faim (0 à 6), fièvre (mois restants), soupes et lazaret (mois de fin), arrivées, départs, décès. Une ville prise repart d'une fiche neuve qui garde habitants, faim et fièvre.

Habitants de départ : 1 200 (village), 3 600 (bourg), 9 800 (ville), 24 000 (capitale). Ils restent entre le quart et le double de ce nombre.

## 1. Disette et épidémie (Europe)

- **Faim** : +1 par mois de manque de grains au marché ou de siège, sauf si des soupes sont en cours ; −2 sinon.
- **Fièvre** : un foyer de trois mois naît, sans tirage, dans un port ou une ville affamée (faim 2 ou plus), selon le rang de la ville et le mois ; le lazaret l'empêche et la fait reculer de 3 mois par mois au lieu de 1.
- **Décès** : 0,3 % des habitants par mois de fièvre, 0,25 % par mois de faim 2 ou plus.
- **Croissance** : +0,2 % tous les trois mois dans une ville sans manque, faim ni fièvre.
- Une ville affamée retire 5 points à son ordre public visé, une ville fiévreuse 4.
- Chaque ville en disette et chaque ville malade pèse sur la stabilité visée du royaume (déjà porté, `stabilite_visee`).

## 2. Refuge

Les familles des villes en peine partent vers la plus grande ville calme et non assiégée du royaume, ou vers le refuge désigné (« Ouvrir un refuge », 12 or). Le refuge accueille 60 personnes par mois, 240 s'il est désigné, sans dépasser le double de sa taille. Il part 0,8 % des habitants d'une ville affamée, 0,3 % sinon.

## 3. Actes d'une ville d'Europe

| Acte | Coût (dîme des hospices) | Effet |
|---|---|---|
| Ouvrir un refuge | 12 | Refuge désigné, 240 places |
| Financer les soupes | 18 (9) | Trois mois : la faim ne monte plus |
| Ouvrir un lazaret | 24 (12) | Trois mois : pas de foyer, fièvre −3 par mois, production −10 % |

Un acte par mois dans la rubrique Provinces.

Une couronne de l'ordinateur, au-delà de 60 or, finance les soupes de sa première ville affamée.

## 4. Succession

La maison régnante change de main à la **relève** : au mois 96 puis tous les 180 mois (tous les 48 aux Provinces-Unies, qui élisent). Un an avant, un avis l'annonce.

- On **investit un candidat** (25 or, légitimité +8) : la ligne directe s'appuie sur la noblesse, la branche cadette sur la bourgeoisie (candidat de la maison ou des villes aux Provinces-Unies).
- La relève est reconnue si légitimité + appui de cet ordre + 12 de garantie familiale atteignent **105** : stabilité +6, autorité +6 (ligne directe) ou −6 (cadette), héritage de la dot. Légitimité 58.
- Sinon, **régence** d'un an : stabilité −20, complot +32, légitimité 30 ; elle coûte 4 or par mois et pèse sur la stabilité visée. « Négocier la fin de la régence » (50 or) : stabilité +12, autorité −8, légitimité 55. À son terme, la régence impose un compromis (légitimité 45).
- **Mariage** (pacte de famille aux Provinces-Unies) avec une couronne alliée ou liée par un traité (60 or) : garantie +12 et dot de 75 or si le lien tient jusqu'à la relève. Une guerre ou la fin de l'alliance le rompt : légitimité −15.
- **Recueillir les serments** (20 or) : légitimité +12, autorité −2.

## 5. Complot et guerre civile

C'est la fronde des trois ordres, pas la couche « agents et ruses » retirée.

- Chaque mois, le complot monte de 5 (stabilité sous 40), 6 (ordre le plus hostile sous 35), 6 (régence), 2 (trois disettes ou plus), 3 (autorité au-dessus de 75) ; il baisse de 3 sinon. À 60, un avis.
- À **90**, hors trêve, **guerre civile** : les trois plus grandes villes d'Europe sans armée de campagne à l'arrêt (ni capitale, ni ville assiégée) refusent l'impôt ; force rebelle 72, six mois ; stabilité −12. Chaque ville rebelle perd 20 d'ordre visé.
- Chaque mois de guerre, une armée immobile dans une ville rebelle retire 12 à la force ; stabilité 50 ou plus : −6 ; aucune ville tenue et stabilité sous 40 : +4. À zéro, la paix revient.
- À l'échéance, une ville rebelle non tenue (et non assiégée) fait sécession, autorité −14, puis la paix.
- Fin de conflit : complot 12, stabilité +12, douze mois de trêve. « Accorder une paix générale » (80 or) y mène aussi, autorité −12.
- **Renseignements** : sans enquête, on ne connaît le complot que par une rumeur, par tranches de 20 et bruitée. « Recouper les dépêches » (10 or) donne l'ordre le plus hostile et la valeur exacte pendant trois mois. « Parlementer » (18 or) : appui +10, et si c'est le meneur, complot −30 (force rebelle −24). « Écarter les chefs » (8 or, hors guerre) : appui −12, complot −45 si la cible est juste, sinon +25 et stabilité −10.
- L'ordinateur paie la paix au-delà de 140 or, parlemente avec le meneur au-delà de 50 or quand le complot passe 42, négocie la fin de la régence au-delà de 120 or, investit un candidat un an avant la relève et recueille les serments six mois avant si la légitimité est sous 70.
- Une régence ou une guerre civile sous 40 de stabilité attise aussi la contestation outre-mer (`possessions.gd`).

## 6. Trésor royal (France, Angleterre, Espagne, Provinces-Unies, Portugal)

- **Emprunt** : un seul à la fois, à intérêts fixes. Base = 40 × (recettes du mois / 40, arrondi, au moins 1). Court : la base à 5 % sur 6 mois ; long : le double à 10 % sur 12 mois. Mensualité = total à rendre / durée, arrondie au-dessus.
- **Échéance** à chaque clôture : les mensualités dues depuis la dernière plus l'impayé, prises sur tout le trésor ; ce qui manque est reporté (avis « Échéance impayée »).
- **Solder la dette** : verser le reste d'un coup.
- **Projection** : trésor à la fin de chacun des douze prochains mois au solde ordinaire, échéances comprises ; « Risque de faillite dès … » au premier mois sous zéro.

## 7. Provinces : fiscalité locale et commerce

- Fiscalité d'une ville, un cran par mois : allégée (recette −20 %, ordre visé +12), normale, forte (recette +20 %, ordre visé −12).
- **Comptoir de commerce** (50 or) : recette +20 % hors blocus, siège et razzia.
- Les **travaux** (moulins, tissages) sont les ateliers des marchés (`decider_marche`, action `batir`).
- **Prospérité** affichée : ordre × 0,4 + habitants / 800 (30 au plus) + recette × 1,5 (30 au plus), −20 en siège, pillage ou occupation récente.

## Écarts avec l'ancien jeu

- **Sécession** : une ville perdue à la fin d'une guerre civile se soulève comme une révolte de l'économie (même avis) : elle chasse ses officiers (pas de revenu pendant un mois) ou revient à son maître de 1607. La carte n'a pas de maître « indépendant ».
- **Trésor** : la projection ne compte pas encore les paiements des traités (subsides, remboursements) ; un impayé donne un avis mais ne met pas la partie en pause.
- **Comptoir** : une seule spécialité par ville de marché, comptoir ou atelier (refus des deux côtés).
- **Recrues** : l'ancien jeu ôtait ou ajoutait une recrue par dix habitants. Godot n'a pas encore de réservoir de recrues par ville : la règle rend ce nombre, que personne ne lit.
- **Marchés** : les facteurs de besoin et de production selon les habitants (`Provinces.facteurs`) sont portés mais pas encore lus par `couronne_marches.gd`.
