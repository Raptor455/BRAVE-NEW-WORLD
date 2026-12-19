# Camp de base, famille et héritier

Règles pures : `jeu/simulation/camp.gd`. Test : `jeu/tests/test_camp.gd`. Commandes (temps 2) : `jeu/commandes/camp.gd`.

Domaine neuf, voulu par Baptiste le 16 décembre 2026 (esprit Mount & Blade). L'ancien jeu n'a pas de règle à reprendre : pas d'outil `outils/regles/camp.cjs` ni de références tirées de la V250. Les nombres ci-dessous sont des premiers réglages, prouvés par le test et faits pour être recalés en jouant.

## 1. Le camp de base

La compagnie installe **un** camp dans les campagnes : près d'un village ou en rase campagne, jamais dans une ville (elle y loge chez l'habitant), jamais dans une province disputée par une guerre. L'installation coûte **40 or**. La compagnie peut déménager son camp pour le même prix, aux mêmes conditions de lieu : on emporte tous les bâtiments sauf la palissade, laissée sur place avec les vivres du grenier ; le chantier en cours est perdu et le camp ne sert à rien pendant **7 jours**.

### Cinq bâtiments, un niveau chacun

Un seul chantier à la fois, payé d'avance. Le chantier avance d'un jour par jour, que la compagnie soit là ou non.

| Clé | Bâtiment | Prix | Jours | Entretien / semaine | Effet |
|---|---|---|---|---|---|
| grenier | Grenier | 30 | 6 | 1 | Garde jusqu'à 60 jours de vivres. Au camp, la troupe mange dans le grenier avant ses vivres portés. |
| infirmerie | Infirmerie | 35 | 8 | 1 | Le tiers des hommes tombés en bataille revient guéri au bout de 14 jours (un dixième sans infirmerie). |
| exercice | Terrain d'exercice | 40 | 10 | 2 | Chaque semaine complète au camp donne 1 d'expérience aux unités, jusqu'à 3. |
| palissade | Palissade | 25 | 5 | 0 | Divise par quatre le risque de pillage du camp laissé sans garde. |
| logis | Logis du capitaine | 50 | 12 | 2 | La famille vit au camp : l'héritier y est instruit (voir 3) et le chef s'y repose. |

### Entretien et pillage, chaque semaine

- L'entretien sort de la caisse. S'il manque, aucun bâtiment ne fait effet tant qu'il n'est pas payé, palissade comprise. Au bout de **4 semaines impayées** de suite, le bâtiment le plus cher est perdu (avec ses vivres si c'est le grenier) et le compte repart à zéro.
- Un camp **sans garde** (ni la compagnie ni une garnison de camp) dans une province **en guerre** risque le pillage : **8 %** par semaine, **2 %** avec palissade. Un pillage vide le grenier et arrête le chantier en cours (il faudra le payer de nouveau). En paix, aucun risque.

## 2. Le chef et sa mort, très rare

Le chef de la compagnie vieillit d'un an chaque année. Sa mort se tire **chaque jour** avec le hasard à graine de la partie, au taux annuel du tableau divisé par 360 :

| Âge | moins de 40 | 40 à 49 | 50 à 59 | 60 à 69 | 70 et plus |
|---|---|---|---|---|---|
| Mort dans l'année | 0,5 % | 1 % | 3 % | 7 % | 15 % |

À la bataille : **1 %** de mort si la compagnie est battue, **0,2 %** si elle gagne, comme les morts rares de Bannerlord. Le logis ne change pas ces taux (il aide l'héritier, pas la santé : plus simple).

Sur une partie de 1607 à 1815, cela donne en moyenne une succession tous les trente à quarante ans : on joue une dynastie de capitaines.

## 3. Famille et héritier

Au départ (1607) : le chef a **30 ans**, une épouse de **22 ans**, un fils de **6 ans** et un frère cadet de **25 ans**. Les noms se choisissent à la création de la compagnie (écran du fil EC).

- **Naissances** : tant que l'épouse a moins de 40 ans, 25 % de chances d'une naissance par an (tirée chaque jour), fils ou fille à pile ou face.
- **Majorité** : 16 ans.
- **Ordre de succession** : (1) l'héritier désigné par le chef (enfant, frère ou sœur, neveu, oncle), s'il est vivant et majeur ; puis l'aîné des majeurs, les fils avant les filles, parmi (2) les enfants, (3) les frères et sœurs, (4) les neveux, (5) les oncles ; à défaut, l'aîné des mineurs parmi les enfants, puis les frères et sœurs, puis les neveux, sous **régence** de sa mère, ou à défaut du plus fidèle officier, jusqu'à ses 16 ans. Sans personne, la compagnie est dissoute (fin de la partie pour ce joueur).
- **Liens après une succession** : tout se relit depuis le nouveau chef. Si un enfant succède, ses frères et sœurs restent dans la succession, ses oncles aussi, sa mère devient régente possible. Si un frère succède, les enfants du défunt deviennent ses neveux (après ses propres enfants) et la veuve ne donne plus d'enfants à la maison. Les parents plus éloignés sortent de la succession.
- **Talents** (gestion, cour, commandement, de 0 à 5) : un enfant reçoit à 16 ans la moitié (arrondie au-dessous) de ceux du chef de ce moment, plus **1 par talent** s'il a grandi au logis du camp (au moins 8 ans passés dans un camp avec logis).
- **Ce que coûte une succession**, une seule fois : renom × 0,8 (arrondi au-dessous), moral de la troupe −10, fidélité des officiers −10. Avec une régence : renom × 0,6 et moral −20. La régence prend fin à 16 ans, quand le jeune chef reçoit ses talents.

## 4. Postes pour la famille à l'étranger (proposition pour Baptiste, non construite)

Un membre majeur de la famille, autre que le chef et l'héritier désigné, pourrait être placé hors de la compagnie, un poste à la fois par membre. Il quitte le camp mais reste dans la succession.

| Poste | Où | Avantage proposé | Risque |
|---|---|---|---|
| Page puis gentilhomme de cour | Paris, Madrid, Londres, Vienne… | +1 de faveur par an auprès de cette couronne (fil D) | rien |
| Officier dans une armée étrangère | une couronne en guerre | +1 talent de commandement tous les 3 ans ; la compagnie sait où sont ses armées | mort au combat (taux du chef) |
| Associé d'une maison de commerce | Amsterdam, Séville, Lisbonne, Venise | 5 or par mois | faillite rare |
| Facteur outre-mer (après la colonisation) | un comptoir ou une colonie | ouvre une route commerciale pour la compagnie (fil COM) | maladies (règle d'épidémie, fil NAT) |
| Mariage arrangé | une maison noble d'un royaume | +3 de faveur d'un coup, dot de 30 or | le membre quitte la succession |

**Recommandation** : construire les deux premiers postes (cour et armée étrangère) avec la diplomatie du fil D, le reste avec le commerce et la colonisation. Pas de religion avant la v1, donc pas de poste d'Église.

## Choix faits

- **Pas de références de l'ancien jeu** : rien de comparable n'existait. Le test prouve chaque règle sur des cas écrits à la main et vérifie, sur 2 000 tirages, que la mort du chef reste rare.
- **Les fils d'abord** (décision de Baptiste, 17 décembre) : dans chaque rang de la succession, l'aîné des fils passe avant l'aînée des filles. Le chef peut quand même désigner une fille.
- **Un niveau par bâtiment**, cinq bâtiments, comme le verdict « bâtiments de ville » de l'inventaire.
- **Le temps** compte en jours (le fil T donne le jour du pas). Les tirages quotidiens sont un réel entre 0 et 1 tiré d'un hachage (graine de la maison, jour, membre), jamais le hasard du moteur ; la graine est prise une fois à `monde.hasard` à la fondation (voir Temps 2).
- **État** : seulement des nombres, des textes, des listes et des dictionnaires ; un bâtiment construit vaut 1.

## Temps 2 (branchement, fait)

`monde.etat.camp[id de compagnie] = {camp, famille, graine}`. La maison naît avec la compagnie (`fonder`, appelé par `Compagnie.creer`) : le chef est le capitaine, à l'âge choisi à la création ; épouse Anne 22 ans, fils Henri 6 ans, frère Charles 25 ans. Chaque jour : chantier, morts (chef : succession, le capitaine de la compagnie change de nom et d'âge, renom, moral et fidélité des officiers baissent), naissances, fin de régence. Chaque semaine (jour multiple de 7) : entretien pris dans la caisse, pillage si la province est disputée (maître du lieu en guerre et armée ennemie à moins de 150 km) et que la compagnie n'y fait pas halte. Les places fortes comptent comme des villes. Après une succession, un officier dont la fidélité tombe à 0 s'en va. Les tirages sont un hachage de (graine, jour, membre) : la graine est tirée une fois du hasard commun, à la fondation (seul décalage pour les autres domaines).

Commandes : `installer_camp`, `demenager_camp` (à la halte de la compagnie, hors des villes), `construire {batiment}`, `designer_heritier {membre}`. Rubrique « Maison » de l'écran Compagnie : famille, héritier, camp, bâtiments, chantier, entretien, et les boutons.

Branchés (T10, `_au_camp`) : chaque jour où la compagnie fait halte au lieu de son camp, elle mange un jour de vivres au grenier avant ses vivres portés, puis range au grenier ce qu'elle porte au-delà de **7 jours** (choix de ce chantier : la règle ne disait pas comment le grenier se remplit) ; chaque semaine complète de halte au camp avec un terrain d'exercice donne 1 d'expérience (`xp`) à chaque régiment, jusqu'à 3. La rubrique Maison montre les jours de vivres du grenier.

Pas encore branchés : effets de l'infirmerie (blessés guéris) et du logis (talents) ; mort en bataille ; dissolution sans héritier (notée au journal seulement).
