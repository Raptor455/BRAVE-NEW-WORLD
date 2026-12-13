# Effectifs historiques de 1607

Décision de Baptiste du 12 décembre 2026 : « pour les effectifs, restons historiques ». Code : bloc
`src/campagne/168-effectifs-1607.part`, `src/bataille/024` (échelle), `101` (départ), `081` (régiments de
l'ordinateur). Contrôle : `node outils/controle/effectifs1607.js`.

## Avant, après

| | Avant | Après |
|---|---|---|
| Régiment de ligne (piquiers, mousquetaires, arquebusiers) | 2 400 | 1 200, soit dix compagnies de 120 |
| Tercio | 3 000 | 1 500 |
| Cuirassiers, reîtres | 1 000 | 500 |
| Chevau-légers, dragons, enfants perdus, partis de guerre amérindiens | 1 200 | 600 |
| Batterie légère, batterie lourde | 48, 64 | inchangé (servants et charretiers de 4 et 3 pièces) |
| Garnison d'un bourg | 5 régiments, 7 200 hommes | 1 compagnie soldée et 4 de milice, 720 hommes |
| Garnison d'une grande ville | 6 régiments, 12 000 hommes | 4 compagnies soldées et 2 de milice, 1 200 hommes |
| Port-Royal, Jamestown | 1 régiment de 2 400 | 1 compagnie franche de 120 |

En bataille, un carré vaut un dixième du régiment : c'est désormais une compagnie d'environ 120 hommes.

## Effectifs au printemps 1607

Mesurés par le contrôle, garnisons comprises. La colonne « repère » donne l'ordre de grandeur retenu ; ces
repères sont cités de mémoire d'après les ouvrages courants (Parker pour l'armée de Flandre, Lynn pour la
France, 't Hart pour les Provinces-Unies) et restent à vérifier sur pièces.

| Puissance | Avant | Après | dont en campagne | Repère |
|---|---|---|---|---|
| Espagne | 783 000 | 101 000 | 38 800 | 100 000 à 150 000 hommes pour toute la monarchie, dont 40 000 à 50 000 en Flandre |
| France | 184 000 | 27 600 | 11 400 | 10 000 à 20 000 soldés en paix, garnisons en plus |
| Provinces-Unies | 94 000 | 28 800 | 21 400 | 30 000 à 50 000 à la veille de la trêve |
| Angleterre | 129 000 | 20 100 | 8 900 | pas d'armée permanente ; quelques milliers d'hommes en Irlande, milices |
| Portugal | 141 000 | 17 000 | 3 500 | quelques milliers d'hommes, places d'Afrique et du Brésil |
| Suède | 61 000 | 12 800 | 7 900 | 10 000 à 20 000 |
| Danemark | 72 000 | 14 500 | 8 700 | 10 000 à 20 000 pendant la guerre de Kalmar |

L'Angleterre et le Portugal restent au-dessus de leur repère : chaque bourg garde ses cinq unités pour que les
sièges gardent leur équilibre. La plus grosse armée de campagne est celle de Spinola : 16 régiments, 15 200 hommes.

## Ce qui ne change pas

Le jeu compte par régiment : coût de levée, solde, vivres, places à bord, force dans la résolution automatique.
Diviser l'effectif d'un régiment par deux ne touche donc ni l'or ni l'issue des combats. En bataille, les pertes
sont multipliées par le même facteur que les effectifs : durée et issue inchangées (banc `essai-ps.js`).

Les garnisons gardent le même nombre d'unités par ville. Une compagnie soldée coûte 54 or (76 pour la compagnie
de presidio espagnole) et la milice 26, payée aux deux cinquièmes : ce sont les moyennes mesurées avant le
changement, pour que la force des places et la solde de chaque puissance restent les mêmes. Une compagnie
derrière un rempart pèse donc autant qu'un régiment d'avant dans un siège résolu automatiquement.

Les hommes mobilisables d'une ville sont divisés par deux, comme les régiments qu'ils remplissent.

## Règles nouvelles

- Une compagnie de garnison ou de milice ne peut pas rejoindre une armée de campagne.
- L'ordinateur ne lève plus de troupes antiques : chaque puissance complète ses armées selon son armée type
  (`PS_ARMEE`), les États neutres d'Europe et les nations amérindiennes ont leurs propres proportions (`IAC_1607`).
- Plafond des armées de campagne de l'ordinateur (`EFF_PLAFOND`, en régiments) : Espagne 60, Provinces-Unies 36,
  France 30, Angleterre 18, Suède 18, Danemark 16, Portugal 10 ; moitié en plus en guerre contre une autre
  puissance. Le joueur n'a pas de plafond.
- Départ : Spinola 16 régiments à Bruxelles, Velasco 6 à Anvers, Fuentes 8 à Milan, Benavente 3 à Naples ;
  Maurice de Nassau 14 à La Haye, Ernest-Casimir 6 à Middelbourg, Frédéric-Henri 6 à Leyde.

## Limites connues

- Dans une bataille jouée, une compagnie de garnison aligne dix petits carrés de 24 hommes et perd la même part de
  ses hommes qu'un régiment sous le même feu : 240 hommes y tiennent donc comme 1 200, comme dans la résolution
  automatique. C'est voulu pour garder l'équilibre des sièges, mais discutable hors des murs (sortie en rase campagne).
  À reprendre avec le chantier des sièges.
- Les anciennes parties de 1607 sont converties au chargement (`S.eff17`) : régiments ramenés à la nouvelle
  échelle, garnisons changées en compagnies.
- Les mercenaires, auxiliaires de village et levées paysannes du joueur gardent leurs types d'origine ; le lot
  « identité » (bloc 164) les renomme.
