# Mode pays (couronne)

Cahier du fil V3-CO. Références : `jeu/tests/references/couronne.json` (12 règles, 143 cas), produites par `node outils/regles/couronne.cjs`. Données : `jeu/donnees/1607/buts.json`, produites par `node outils/donnees/extraire.cjs`. Règles : `jeu/simulation/couronne.gd`. Test : `jeu/tests/test_couronne.gd`.

## Ce que fait le mode pays

On joue directement une grande puissance. Le royaume a **trois ordres** (noblesse, clergé, bourgeoisie) dont l'appui va de 0 à 100, une **autorité**, une **stabilité** et une **légitimité**. Le joueur prend peu de décisions, mais elles pèsent : accorder ou révoquer un privilège, lever une contribution, réunir les États. Chaque mois, les États reviennent doucement vers leur équilibre. La stabilité agit sur l'ordre public des villes et sur le budget. Cinq **buts nationaux** donnent le score, jugé à la paix d'Utrecht.

Les marchés (grains, bois, draps, édits) ont leur cahier : [marches.md](marches.md).

Temps 1 (ce cahier) : les règles pures, prouvées contre l'ancien jeu. Temps 2 : l'état par puissance dans `monde.etat.couronne`, les commandes, la clôture du mois, le branchement sur l'économie, la diplomatie et l'IA.

## 1. Les royaumes en 1607

- **Origine** : bloc `173-gouvernement-1607` (`royaumes`, `creer`).

| Puissance | Maison | Noblesse | Clergé | Bourgeoisie | Autorité |
|---|---|---|---|---|---|
| France | Bourbon | 54 | 51 | 47 | 62 |
| Angleterre | Stuart | 47 | 54 | 58 | 58 |
| Espagne | Habsbourg | 56 | 63 | 40 | 66 |
| Portugal | Habsbourg | 46 | 57 | 56 | 50 |
| Provinces-Unies | Orange-Nassau | 42 | 51 | 70 | 46 |
| Suède | Vasa | 53 | 52 | 47 | 57 |
| Danemark | Oldenbourg | 54 | 49 | 53 | 60 |

Stabilité 62 et légitimité 55 partout. Ces valeurs sont aussi l'**équilibre** vers lequel le royaume revient. La relève du pouvoir tombe au bout de 8 ans (4 ans aux Provinces-Unies) : elle sera portée au temps 2.

## 2. Stabilité visée

- **Origine** : `mouvements`.

```
cible = 58 + plancher((autorité − 50) / 4) + arrondi((appui le plus faible − 45) / 2)
      + arrondi((légitimité − 45) / 5) − min(16, 2 × villes en disette + villes malades)
      − 17 en régence − 20 en guerre civile          bornée entre 0 et 100
```

La France de 1607 vise 64.

## 3. Clôture mensuelle des États

- **Origine** : `etats`.

Tous les trois mois (mois 0, 3, 6…), chaque ordre et l'autorité bougent **d'un point** vers leur but :

```
but d'un ordre = appui de 1607 + 18 s'il a son privilège − 3 × (privilèges des deux autres) − 10 si le trésor est vide
but de l'autorité = autorité de 1607 − 10 × privilèges accordés
```

Chaque mois, la stabilité se rapproche de la cible de +2 ou −3 au plus, et perd 1 de plus si le trésor est vide (moins de 1 or).

## 4. Les décisions des États

- **Origine** : `choix` (rubrique « États ») et `decider`.

| Décision | Coût | Effet | Refusée si |
|---|---|---|---|
| Accorder un privilège | 0 | Appui de l'ordre +18, autorité −8, stabilité +3, 1 or par mois, plus l'effet propre | autorité sous 8 |
| Révoquer un privilège | 12 | Autorité +8, appui −22, stabilité −5 | |
| Lever une contribution | 0 | +55 or, appui des trois ordres −12, stabilité −8, autorité +4 | dans les 4 mois d'une levée ; un ordre sous 12 |
| Réunir les États | 30 | Appui de chaque ordre +6, stabilité +5, autorité −3 | autorité sous 3 |

On ne revient sur un privilège que 6 mois après l'avoir changé. Un seul acte par mois. Il faut avoir l'or du coût.

| Privilège | Ordre | Effet propre |
|---|---|---|
| Offices héréditaires | Noblesse | Frais de campagne divisés par deux |
| Dîme des hospices | Clergé | Secours et lazarets à moitié prix (temps 2, avec les villes) |
| Charte des métiers | Bourgeoisie | +3 or par mois aux douanes |

## 5. Budget de la couronne

- **Origine** : `budget`, `service`, `consommation`.

```
accord = 2 si les trois privilèges sont accordés et chaque appui ≥ 50
fisc   = accord + 3 (charte des métiers) − privilèges accordés
       + 2 si autorité ≥ 74, −2 si autorité < 40
       + 2 si stabilité ≥ 72, −3 si stabilité < 40
frais de campagne = plafond(plafond((régiments hors du royaume + 2 × ceux qui hivernent) / 5) × train × ½ si offices)
crise  = 4 en régence + 8 en guerre civile
net    = fisc − frais − crise         (à ajouter aux recettes des villes)
```

**Train de campagne** : ordinaire (frais × 1, vivres × 1), allégé (aucun frais, vivres × 1,25), magasins mobiles (frais × 2, vivres × 0,72). En hiver, les vivres sont multipliés par 1,45 de plus.

**Ordre public** : chaque ville du royaume reçoit `arrondi((stabilité − 60) / 5)`, borné entre −10 et +7, et −20 si elle s'est soulevée.

**Choix du train** : un par mois, sans coût (rubrique « Campagne »), refusé s'il est déjà en place.

## 5 bis. Les couronnes de l'ordinateur

- **Origine** : `ia` (rubriques États et Campagne). Fonction `decisions_ia(royaume, mois, trésor)`.

Chaque mois, dans cet ordre, chaque ordre étant signé avant de choisir le suivant :
1. Trésor sous 30, stabilité d'au moins 55 et aucun ordre sous 35 : **lever une contribution**.
2. Sinon, un mois sur six : l'ordre le plus faible (le premier en cas d'égalité), s'il est sous 48, sans privilège, et l'autorité au-dessus de 40, reçoit **son privilège** ; sinon, stabilité sous 40 et trésor au-dessus de 100 : **réunir les États**.
3. **Train** : allégé sous 65 d'or, magasins mobiles si le mois suivant est d'hiver et le trésor dépasse 250, ordinaire sinon.

Un ordre refusé reste tenté, comme dans l'ancien jeu. Les secours aux villes affamées, les colonies, les complots et la succession viendront avec leurs règles.

## 6. Charges d'empire

- **Origine** : bloc `165-equilibre-empire`, `MIL_PAYE` du bloc 058.

Au-delà de 15 villes, chaque ville coûte 0,25 % des recettes en administration, jusqu'à 30 % (l'Espagne de 1607, 107 villes : 23 %). Une milice à plus de 800 km de la capitale touche 40 % de sa solde au lieu de 20 % : le supplément est `solde annuelle / 12 × 0,2`, moitié en garnison.

## 7. Buts nationaux et score

- **Origine** : bloc `162-buts-et-fin` (`BUTS`, `BZ`, `butsEval`, `butsVerdict`).

Cinq buts de 20 points par puissance, comptés au prorata. La part d'un but se lit selon sa sorte : établissements dans une zone, lieux tenus, part des lieux de départ gardés, or de commerce par an, premier revenu de commerce, nations amérindiennes liées par traité, navires de guerre. La mesure vient des autres domaines (colonisation, sièges, commerce, nations, mer) : `part_d_un_but(but, mesure)` la reçoit toute faite.

Verdict : triomphe à 85, victoire à 70, paix honorable à 45, défaite en dessous.

## 8. Dans la partie (temps 2)

- État : `monde.etat.couronne.royaumes` (les sept couronnes, forme de `creer()`) et `budgets` (dernier mois clos). Le trésor est celui de l'économie.
- Commandes : `prendre_couronne {puissance}` (une couronne sans maître, une seule par joueur ; le joueur est noté dans `monde.etat.diplomatie.maitres`) et `signer_acte {puissance, action}` (actions de la section 4 et `train_*`). L'ordinateur signe sous le nom `ia` ou `ia:<couronne>` tant qu'aucun joueur ne tient la couronne.
- Clôture : le jour où le temps ouvre un mois, après l'économie. Pour chaque couronne : fin de la régence échue, solde fiscal du mois au trésor (une dette prend ce qui reste, jamais sous zéro), puis `cloture()`. Le mois compté est celui qui s'ouvre (mars 1607 = 0).
- Lu par l'affichage : `puissance_du_joueur`, `royaume`, `decisions_du_mois`, `tresor`, `mois`.
- Pas encore lus : régiments hors du royaume (frais de campagne à zéro), disettes et fièvres, charges d'empire, ordre public des villes (à lire par l'économie), vivres du train (à lire par le ravitaillement), marchés et buts.

## Choix faits

- Les noms suivent le jeu : `stabilite` (ancien `paix`), `autorite` (ancien `pouvoir`), `privileges` (ancien `lois`), `contribution` (mois de la prochaine levée). Les actions s'appellent `privilege0`, `privilege1`, `privilege2`, `lever`, `convoquer`.
- Les règles rendent un nouveau royaume au lieu de modifier celui qu'on leur donne : le test le vérifie.
- La fronde reste un simple drapeau `guerre_civile` qui pèse sur la stabilité et le budget. Son déclenchement passait par le complot et les agents : pas d'agents ni de ruses avant la v1 (décision du 17 décembre).

## Pas encore porté

| Règle | Bloc | Quand |
|---|---|---|
| Succession, régence, mariages | 173 `succession` | Temps 2, avec la diplomatie (fil D) |
| Fronde et guerre civile (déclenchement, sécession) | 173 `intrigues` | Temps 2, sans agents ni renseignements |
| Population, disettes, refuge, secours, lazaret | 173 `habitants`, `interieur` | Temps 2, avec les villes |
| Statut des villes d'outre-mer, foire, amnistie | 173 `outremer` | Avec la colonisation (fil COL) |
| Réserve de vivres livrée à une armée | 173 `ravitailler` | Temps 2, avec le ravitaillement |
| IA du gouvernement | 173 `ia` | Règle portée (`decisions_ia`) ; le fil IA émet les commandes `signer_acte` |

## Propositions adoptées

Baptiste a adopté les quatre recommandations le 17 décembre 2026 (« parfait adopte »). L'arbre de découvertes est retenu comme plan, à construire après la v1.

**1. Les 4 décisions du gouvernement (adopté).** L'écran à 4 boutons (fil EG) a besoin de décisions courtes. *Décision* : **Privilège** (accorder ou révoquer, un ordre au choix), **Contribution**, **États**, **Édit des marchés** (libre circulation, réserves royales, foires franches). Le train de campagne passe dans l'écran des armées. Les actes sur une ville (refuge, secours, lazaret) se font depuis la fiche de la ville.

**2. Engager des compagnies (adopté).** Une couronne publie une **offre d'engagement** : mission (défendre une place, assiéger, escorter un convoi, tenir une frontière), avance, solde par mois, durée. Une compagnie, de l'IA ou d'un joueur, l'accepte ; la faveur monte quand elle la remplit. *Décision* : une seule forme de contrat, partagée avec le mode compagnie et la diplomatie ; la couronne ne fait qu'émettre l'offre (commande `couronne_engager`) et payer, la mission elle-même passe par les missions des généraux (fil IA).

**3. Date de fin (adopté).** Le bloc 162 juge la partie à la paix d'Utrecht (11 avril 1713), mais le jeu va de 1607 à 1815. *Décision* : Utrecht donne un **premier verdict** sans arrêter la partie, puis de nouveaux buts pour le XVIIIᵉ siècle jusqu'au congrès de Vienne (1815). La Suède et le Danemark n'ont pas encore de buts : en écrire cinq chacun avant de les rendre jouables.

**4. Arbre de découvertes, 1607-1815 (adopté, pas encore construit).** Quatre branches, chacune une suite de découvertes datées qu'on ne peut pas prendre avant leur date historique, et qu'on débloque en y consacrant de l'or chaque mois :
- **Guerre** : mousquet à mèche allégé (1610), salve par rangs (1620), artillerie de régiment (1630), baïonnette à bouchon (1660), fusil à silex (1680), baïonnette à douille (1700), cadence prussienne (1740), artillerie Gribeauval (1765), divisions (1790), corps d'armée (1805).
- **Mer** : flûte (1610), frégate (1640), vaisseau de ligne à trois ponts (1650), signaux de ligne (1670), doublage de cuivre (1770), caronade (1780).
- **État** : intendants (1630), armée permanente (1660), cadastre (1680), banque nationale (1694), conscription (1793), code civil (1804).
- **Monde** : cartes de Mercator révisées (1610), compagnies à charte (1620), chronomètre de marine (1760), vaccine (1798).
*Décision* : peu de découvertes (une trentaine), chacune avec un effet simple et visible (portée, cadence, coût, vitesse), sans arbre à embranchements compliqué. À construire après la v1.
