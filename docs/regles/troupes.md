# Troupes : effectifs, levées, moral, désertion, mutinerie

Cahier du domaine `troupes` (fil Tr de la vague 2). Règles portées dans `jeu/simulation/troupes.gd`, prouvées par `jeu/tests/test_troupes.gd` sur les références `jeu/tests/references/troupes.json` (14 règles, 177 cas), produites par `node outils/regles/troupes.cjs` à partir du texte de l'ancien jeu (`src/campagne`, gelé).

## En bref, pour le joueur

- Un régiment de ligne compte **1 200 hommes**, un tercio **1 500**, la cavalerie 500 à 600, une batterie 48 ou 64 servants. Les places sont gardées par des compagnies (240 hommes, ou 120 pour la milice bourgeoise) qui ne quittent pas leurs murs.
- On lève un régiment **dans une ville que l'on tient**, une levée à la fois par ville : 15 jours pour les tirailleurs, 20 pour l'infanterie et les dragons, 25 pour la cavalerie, 45 pour l'artillerie. Si la ville tombe avant la fin, la levée est perdue.
- Le **moral** (0 à 100) va chaque jour vers une cible d'au plus 2 points. Il monte avec un bon général, au camp, chez soi ; il baisse avec la faim, la solde impayée, l'hiver loin de chez soi, les cols et les grosses pertes.
- Sous 35 de moral, des hommes **désertent** chaque jour. Sous 20, sans solde ou sans pain, l'armée peut se **mutiner** : elle s'arrête et fond jusqu'à ce qu'on paie une prime ou qu'on fasse un exemple.

## Règles

### Types de troupe (`types`)

Lus dans `jeu/donnees/1607/effectifs.json` (fil C). Jours de levée selon le genre (bloc 002, `TRAIN`) :

| Genre | Jours |
|---|---|
| infanterie, cavalerie légère (dragons) | 20 |
| tirailleurs (enfants perdus, guerriers et tireurs amérindiens) | 15 |
| cavalerie | 25 |
| artillerie | 45 |

### Levée (`levee`)

La file d'une ville perd un jour par jour. À zéro, le régiment paraît si la ville est encore tenue. Le prix se paie à la commande (l'économie le prélève, fil E).

### Moral du jour (`moral_du_jour`)

```
cible = 65
      − 10 si fatigue > 60         + 4 au camp fortifié
      + 3 par étoile du général     (− 5 sans général)
      + 12 général aimé             − 12 général impopulaire
      + 5 chez soi                  + 5 à l'abri en ville (garnison)
      − 25 affamée (sauf armée de place) − 15 solde impayée
      − 10 l'hiver hors de ses terres − 8 dans un col
      − 8 si les pertes du jour dépassent 1 % des hommes
armée de place : au moins 55 ; cible bornée entre 5 et 95
moral   += cible − moral, borné à ± 2 par jour
```

Deux notions distinctes : l'armée de campagne mise **à l'abri en ville** (+5) et l'**armée de place**, garnison permanente d'une ville (pas de −25 de faim, plancher de 55). Sans général, les traits ne comptent pas.

### Désertion (`desertion`, `dissolution`)

Sous 35 de moral, chaque régiment perd `(35 − moral) × 0,04 %` de ses hommes par jour, moitié moins avec un général aimé. À 0 de moral : 1,4 % par jour. Un régiment sous 10 % de son effectif plein est dissous. Le joueur est prévenu tous les dix jours si vingt hommes au moins sont partis ce jour-là.

### Mutinerie et remèdes (`mutinerie`, `remedes`)

- Sous 20 de moral, sans solde **ou** sans vivres : 8 % de risque par jour. L'armée s'arrête, la partie se met en pause pour le joueur.
- Mutinée : elle refuse d'avancer, perd 0,3 de moral et 0,3 % des hommes par jour, et se calme seule quand le moral dépasse 40.
- **Prime** (le donativum de l'ancien jeu) : `max(20, 4 × régiments)` or, +20 de moral, fin de la mutinerie.
- **Faire un exemple** (décimation) : −10 % d'hommes, +15 de moral, fin de la mutinerie.
- **Faire un exemple** dissout les régiments tombés sous 10 % et retire au général le trait « aimé ».
- L'ordinateur fait un exemple une fois sur deux, sinon il laisse la mutinerie s'user. Un autre joueur humain décide lui-même.
- Les armées de place et les flottes ne se mutinent pas.

### Après une bataille (`apres_bataille`, `repli`)

Vainqueur +18, vaincu −25, autres armées du camp vainqueur +3, du camp vaincu −4. Le vaincu qui se replie perd 8 % de ses hommes (3 % avec un général prudent ; la dissolution se juge sur les 8 %) et 8 de moral ; sous 30 de moral, encore 5 %.

### Armée type (`composition`)

Chaque puissance a une armée type (`effectifs.json`, `armees_types`, bloc 092) : la France aligne surtout des mousquetaires, l'Espagne des tercios. Pour `n` régiments, chaque type reçoit sa part entière, puis les restes les plus forts reçoivent un régiment de plus (à égalité, dans l'ordre de la table). Sert aux armées de départ et aux levées de l'ordinateur.

### Renfort (`renfort`)

Un régiment qui rejoint une armée apporte son moral : moyenne pondérée par les hommes.

### Solde impayée (`solde_impayee`)

À la clôture du mois, si l'économie signale la solde impayée (`economie.json`, `cloture_tresor`), toutes les armées du camp perdent 10 de moral.

### Plafond de l'ordinateur (`plafond_ordinateur`)

Régiments de campagne qu'une couronne pilotée par l'ordinateur peut solder (bloc 168) : Espagne 60, Provinces-Unies 36, France 30, Angleterre et Suède 18, Danemark 16, Portugal 10 ; moitié en plus en guerre. Le joueur n'a pas de plafond : sa bourse en tient lieu.

### Congés (`conges`)

Dans une ville amie, une fois par mois, si l'armée est fatiguée ou sous 65 de moral : 20 or, −12 de fatigue, +5 de moral. Règle de la V167 du jeu Godot (`jeu/outils/commandement150.cjs`), recopiée en formule.

## Écarté

| Couche | Bloc | Raison |
|---|---|---|
| Mercenaires (désertion × 1,5, 6 % qui partent quand la solde manque) | 031 | Types antiques seulement ; les engagés relèvent du mode compagnie |
| Déserteurs ennemis qui renseignent | 053 | Relève du renseignement et de la vision, pas des troupes |
| Récompenser les braves (colliers d'or) | 053 | Rite romain ; à repenser en 1607 si Baptiste le veut |
| Blessures des généraux, traits « endurci », « intendant » | 031, 053 | Généraux non portés ; seuls étoiles, aimé / impopulaire et prudent (repli) sont pris |
| Ruses (feux trompeurs, bœufs, transfuges) | 052, 053 | Abandon validé des agents et ruses |
| Hommes mobilisables des villes (`popMax`, `popTake`) | 058, 168 | Couche population ; à brancher avec l'économie des villes si on la garde |
| Fusionner et détacher dans l'interface, retour des compagnies en ville | 026, 168 | Ordres du temps 2 (commandes) ; la règle « une compagnie de place ne quitte pas ses murs » est gardée |
| Ateliers de modèles de régiment | 003 | Retravaillé par la compagnie (inventaire) |

## À trancher

| Question | Proposé |
|---|---|
| Garder la décimation, rite romain, sous le nom « faire un exemple » ? | Oui : les exécutions de meneurs existent au XVIIe siècle |
| Prime de mutinerie : le nom « donativum » | « Prime » dans le jeu |
| Hommes mobilisables par ville pour limiter les levées | Plus tard, avec l'économie des villes |

## Branchement dans la partie (temps 2)

- `jeu/simulation/troupes_regles.gd` garde les règles pures ; `jeu/simulation/troupes.gd` tient `monde.etat["troupes"]` (armées, levées, avis) et joue au relevé quotidien (`Temps.nouveau_jour`) : levées, moral, désertion, mutinerie (hasard de la partie).
- Départ : les 24 armées de campagne de `puissances.json`, composées selon l'armée type de leur puissance quand rien n'est précisé. Les garnisons des villes viendront avec les sièges.
- Ordres : `lever_regiment` {camp, lieu, type} (prix payé dans la caisse du camp), `faire_un_exemple` {armee} et `verser_prime` {armee} (max(20, 4 par régiment) or). Un camp obéit au joueur de sa compagnie, ou à l'ordinateur qui signe `ia:<camp>`.
- Pour les autres domaines : `armee(id)`, `armees()`, `effectif(id)`, `moral(id)`, `arretee(id)` (mutinée, ne marche pas), `pertes(id, n)`, `apres_bataille(vainqueurs, vaincus)`, `solde_impayee(camp)`.
- Branché sur la marche : fatigue (`Marche.fatigue`), lieu actuel (`Troupes.ou_est`, dernier lieu atteint) pour « chez soi » et pour la levée, qui rejoint l'armée présente dans la ville.
- Branché sur le ravitaillement : faim (−25) et pertes d'usure du jour (−8 au-delà de 1 % des hommes), lues au relevé précédent ; regain des hommes au repos par `regagner`.
- En attente : les congés (ils baissent la fatigue, tenue par la marche), le maître des villes (état de la carte), col et camp fortifié dans le moral (marche, camp). D'ici là ces entrées valent « non ».
