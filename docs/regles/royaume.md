# Règles du royaume (mode pays) : habitants, outre-mer

Cahier du fil T8 (rattrapage de la V250, lignes FE-57 et FE-59 de la grille). Références : `jeu/tests/references/royaume.json`, produites par `node outils/regles/royaume.cjs`, qui exécute tel quel le gouvernement de 1607 (bloc `173-gouvernement-1607`, `conseil30`). Règles : `jeu/simulation/couronne_provinces.gd`. Branchement : `jeu/simulation/couronne.gd`. Tests : `jeu/tests/test_royaume.gd` (cas de référence), `test_royaume_partie.gd` (dans la partie).

## Fiche civile d'une ville

Chaque ville d'une des sept couronnes a une fiche, refaite à chaque clôture du mois (après les marchés) : habitants, faim (0 à 6), fièvre (mois restants), soupes et lazaret (mois de fin), arrivées, départs, décès ; en Amérique, institution, contestation (0 à 100), foire franche et soulèvement. Une ville prise repart d'une fiche neuve qui garde habitants, faim et fièvre.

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

## 4. Outre-mer

Chaque mois, la contestation d'une ville d'Amérique bouge de : +5 sous une compagnie à privilège, −4 sous une assemblée ; −2 si des biens d'Europe sont arrivés depuis moins de 45 jours (commerce, `fournies`), sinon +1 tant qu'elle est sous 50 à 60 ; +2 un mois sur trois si le royaume est sous 40 de stabilité en régence ou en guerre civile ; +4 en siège ; −4 pendant une foire franche ; −1 sous un gouverneur au-dessus de 61 quand le royaume est calme.

À **85**, la ville se soulève : elle n'envoie plus rien (part exportable 0, ordre −15). Sous **70**, elle reprend ses expéditions. Trois mois après le soulèvement, sauf siège ou capitale, elle **proclame son indépendance** : stabilité −4 (pas plus d'une fois par trimestre).

| Acte | Coût | Effet |
|---|---|---|
| Gouverneur | 10 | Prélèvement ordinaire |
| Assemblée locale | 24 | Contestation −22, puis −4 par mois ; envois ×0,8 ; croissance accrue |
| Compagnie à privilège | 10 | Envois ×1,2 ; contestation +5 par mois |
| Foire franche | 25 | Contestation −12, puis −4 par mois ; envois ×1,15 pendant trois mois |
| Signer l'amnistie | 45 | Fin du soulèvement, assemblée, contestation 40, autorité −5 |

Une couronne de l'ordinateur, au-delà de 60 or, finance les soupes de sa première ville affamée et signe une assemblée (ou l'amnistie) pour une ville d'Amérique au-dessus de 68.

## Écarts avec l'ancien jeu

- **Sécession** : la carte n'a pas encore de maître « indépendant ». La ville reste à sa couronne mais figée (ni envois, ni contestation, ordre −15) jusqu'à l'amnistie. L'ancien jeu la rendait libre et retirait sa garnison.
- **Recrues** : l'ancien jeu ôtait ou ajoutait une recrue par dix habitants. Godot n'a pas encore de réservoir de recrues par ville : la règle rend ce nombre, que personne ne lit.
- **Marchés** : les facteurs de besoin et de production selon les habitants (`Provinces.facteurs`) sont portés mais pas encore lus par `couronne_marches.gd`.
