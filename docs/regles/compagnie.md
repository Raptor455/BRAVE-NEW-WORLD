# Mode compagnie : contrats, solde, officiers, carrière

Références : `jeu/tests/references/compagnie.json` (15 règles, 102 cas), produites par `node outils/regles/compagnie.cjs` (vérifier : `--verifier`). Règles portées : `jeu/simulation/compagnie.gd`, test : `jeu/tests/test_compagnie.gd`.

Quatorze règles sur quinze sont en mode `code` : le texte des blocs 186, 187, 188, 191 et 233 a tourné sous Node, seul l'entourage étant simulé (carte, armées, marché du grain, trésors). La création est en mode `formule` : ses valeurs sont recopiées de `prendre` et `relever`, noyées dans l'écran. Quelques cas absents des références sont prouvés à part dans `test_cas_hors_references`.

## Ce que la règle calcule

Le joueur commande une compagnie libre : une armée sans domaine, payée par des contrats. Elle lève des volontaires dans les villes, paie sa solde chaque semaine, prend un officier, signe un contrat à la fois et gagne du renom et l'appui des couronnes qu'elle sert.

## 1. Création et ralliement (bloc 233)

| | Hommes | Or | Vivres (jours) | Moral | Renom |
|---|---|---|---|---|---|
| Compagnie neuve | 36 | 85 | 12 | 80 | 0 |
| Ralliement après dispersion | 12 | (caisse gardée) | 7 | 50 | 0 |

Effectif maximal d'une compagnie franche en 1607 : 120 (60 × 2, blocs 002 et 168 ; `effectifs.json`).

## 2. Solde hebdomadaire et paie (blocs 191, 233, 187)

```
solde = max(1, plafond(arrondi(hommes) / 6) + paie des officiers − talent de gestion)
```

Les jours multiples de 7, la solde sort de la caisse. Si la caisse ne suffit pas, elle est vidée, le moral perd 15 (au moins 0), chaque unité garde 85 % de ses hommes (nombre réel) et les officiers perdent 30 de fidélité. Sinon ils en gagnent 3.

## 3. Recrues (bloc 233)

```
recrues = max(0, plancher(min(12, ou 18 avec un lieutenant ; réserve de la ville ; 120 − hommes de la première unité)))
```

Un or par homme, en ville seulement, hors siège. Le plafond porte sur la première unité (celle du capitaine), comme dans l'ancien jeu.

## 4. Officiers (blocs 187, 188)

| Clé | Rôle | Prix | Paie / semaine | Effet |
|---|---|---|---|---|
| quartier | Quartier-maître | 10 | 1 | −25 % de vivres consommés en marche |
| secretaire | Secrétaire aux contrats | 15 | 2 | +6 or sur chaque prime |
| lieutenant | Lieutenant | 12 | 2 | lève 18 au lieu de 12 ; +3 de moral par jour de repos en ville |

Postes : 1, puis 2 à 4 de renom, 3 à 8. Fidélité de départ 65, plafond 100. Paie +3, impayé −30, contrat réussi +5, échec −12, commission achevée +10. À 0 ou moins, l'officier part et le recrutement ferme 14 jours.

## 5. Contrats locaux (bloc 233)

Proposés dans la ville où la compagnie fait halte, ou auprès d'un général à moins de 430 km. Un seul contrat à la fois.

| Type | Condition | Prime | Fin | Service |
|---|---|---|---|---|
| Convoi de grain (`blé`) | au moins un lot au marché ; ville voisine du même pays à moins de 300 km (5 au plus, la plus proche joignable) | 22 + 3 × jours de trajet (au-dessus) | jour + jours + 6 | livrer le lot |
| Garde (`garde`) | garnison de la couronne dans la ville | 23 | jour + 10 | 7 jours sur place |
| Liaison (`liaison`) | général en paix | 33 + plancher(km / 10) | jour + 14 + plafond(km / 12) | 3 jours à 15 km au plus |
| Campagne (`front`) | général en guerre | 94 | idem | 7 jours ; la compagnie partage ses guerres |

Une couronne par général, trois au plus, et un trésor de plus de 15. Chaque prime reçoit `2 × talent de cour + min(20, renom) + 6 (secrétaire)`. Si la couronne ne peut pas payer, un convoi passe à la guilde locale pour 16 or. Un contrat rempli ne revient pas avant 21 jours (`accompli`).

Signature : la prime est réservée sur le trésor de l'employeur ; un convoi emporte un lot. Règlement réussi : prime versée, renom +2, appui de la couronne +1, expérience +1 pour le capitaine et chaque unité. Échec (délai, objectif perdu, garnison dispersée, rupture) : prime rendue, renom −2 (au moins 0), le lot revient au marché.

Chaque jour : garde sur place = un jour de service et un jour de vivres par unité ; garde finie = moral de la garnison +8. Près du général = un jour de service ; fini = moral du général +5. Paix signée pendant une campagne = réussite.

## 6. Commissions auprès d'un général (blocs 186, 188)

```
base = plafond(hommes / 6) × 2 + (16 sur 90 jours, 11 sur 30) + 2 × cour + 6 (secrétaire) + min(8, renom)
quinzaines = durée / 15 ; prestige = appui ≥ 2 et 90 jours (+4 par quinzaine)
fixe : base ; avance : base − 6 par quinzaine et 4 × quinzaines à la signature ; victoire : base − 4 et 9 × quinzaines de bonus
```

Signature : 30 ou 90 jours, employeur à 420 km au plus, aucun contrat ni commission en cours, un seul compte par employeur, trésor suffisant, pas pendant le délai d'un employeur trahi. La prime entière est réservée.

Si le général disparaît (mort, embarqué, en garnison ou passé à un autre camp), la commission finit en échec. Chaque jour à 15 km au plus du général : présence +1 et un jour de vivres par unité. Toutes les 15 jours : 10 jours de présence au moins, sinon fin en échec ; la quinzaine est versée et le général gagne 3 de moral. Fin réussie : appui +3 (90 jours) ou +2, fidélité +10, renom +4. Échec : renom −2, fidélité −12, et si une avance avait été versée, l'employeur refuse toute commission 30 jours. Le reste de la prime revient à l'employeur.

## 7. Carrière (blocs 188, 191)

Appui par couronne (`appuis`), expérience du capitaine : un point de talent tous les deux points d'expérience. Talents gardés : `cour` (primes, +2 or par rang) et `gestion` (solde, −1 or par rang), deux niveaux au plus, placés par la commande `apprendre_talent` (rubrique Renom, boutons visibles seulement avec un point à placer). Le capitaine gagne aussi 1 point d'expérience par an (bloc 191, même dispersé).

## Écarté

Validé par Baptiste (partie 5 de `STUDIO/INVENTAIRE.md`) : finance et politique privée (blocs 198 à 230 : actionnaires, bourse, banquiers, ambassades, ligues, mandats territoriaux, chartes), compagnie maritime, établissements (caserne, palais : les postes ne dépendent que du renom). Reportés : lieutenants détachés et succession (191, 215), compagnies rivales (196), lien durable avec une couronne (222), butin et vétérans (188). L'ancien écran « Contrats » devient des offres dans les villes et villages. Le passage d'une compagnie royale louée au rôle de capitaine (caisse de 68, bloc 233 `passation`) n'est pas porté : on crée sa compagnie au départ.

## Dans la partie (temps 2)

`jeu/simulation/compagnie.gd` tient `etat.compagnie.compagnies` (une fiche par compagnie, voir l'en-tête du script) ; les règles pures sont dans `compagnie_regles.gd`. La troupe est une armée des troupes (camp = id de la compagnie), sa position vient de la marche, les guerres de la diplomatie. Chaque jour : lieu à jour, paie les jours multiples de 7, mission du contrat. Si l'armée a disparu, la compagnie est dispersée : le contrat échoue, le renom tombe à 0, et le joueur rallie les fidèles au lieu de levée par la commande `rallier` (bouton « Rassembler les hommes », comme `cfRally` de l'ancien jeu).

Commandes : `creer_compagnie` (36 hommes au lieu choisi ; en option `capitaine` et `age` de 18 à 60 ans, et `maison` {nom, devise, origine, enfants} : les six origines de l'ancien bloc 195 (soldat de fortune +2 d'expérience, petite noblesse 1 appui au pays de départ, maison marchande +20 or, famille exilée 2 appuis en France ou en Angleterre, aventurier colonial un rang de navigation, noté mais sans effet depuis l'abandon de la compagnie maritime, héritier ruiné un titre local et une dette de 30 or à 90 jours, relancée tous les 30 jours avec 1 de renom perdu) ; sans enfant ou trois enfants avec un capitaine de 42 ans au moins), `rallier`, `acheter_vivres` (7 jours par régiment au prix du grain de la ville, lot ÷ 50 comme l'ancien `grain()`, calculé sur le stock d'ouverture du bloc 169 tant que les marchés ne vivent pas dans la partie ; 7 or hors des villes d'Europe d'une couronne, dans la limite des bagages, en halte dans une ville), `signer_contrat {offre}`, `rompre_contrat`, `recruter`, `engager_officier {officier}`, plus `marcher`, `halte` et `marche_forcee` de la marche. Lecture pour l'écran : `vue_compagnie(monde, id)`. Faits d'armes (victoires, défaites, places prises) notés par la bataille (`noter_bataille`) et les sièges (`noter_prise`, compagnie en halte dans la place prise).

La caisse de la compagnie et le trésor des couronnes sont ceux de l'économie (`caisse`, `payer`, `encaisser`) : la prime est prise au trésor de l'employeur à la signature, versée à la compagnie ou rendue au règlement. Simplifications en attendant d'autres domaines : réserve de 500 hommes par ville (pas de population), un lot de grain dans chaque ville d'une couronne (pas de marché), garnison = une armée de la couronne présente dans la ville. Les effets d'un contrat sur les autres (moral du général +5, de la garnison +8, vivres de garde) et les commissions de 30 ou 90 jours restent à brancher. Écarts assumés avec l'ancien jeu : le moral d'un impayé passe par la règle des troupes (`solde_impayee` : −10 et un mois sans solde, au lieu de −15) ; la troupe naît au moral de base des troupes (65, au lieu de 80) ; le ralliement donne 18 hommes au lieu de 12, car les troupes dissolvent un régiment sous 10 % de son plein. Le recrutement ne décompte pas encore la réserve des villes et se fait dans toute ville où l'on fait halte.

## Pour la suite

- Campagne (`front`) : l'ancien jeu recale chaque jour les guerres de la compagnie sur celles de l'employeur et la remet en paix au règlement. `signature_locale` ne rend que les guerres du jour de la signature ; le branchement devra refaire ce recalage chaque jour.
- Départ d'un officier : `partis()` dit qui s'en va ; le branchement ferme le recrutement 14 jours (`ATTENTE_APRES_DEPART`).

## À trancher

- Les impayés laissent des effectifs réels (30,6 hommes). Proposé : garder le réel dans l'état, arrondir à l'affichage, comme l'ancien jeu.
- Le marché du grain du bloc 233 (lots de 10) dépend du marché des villes, non porté. Proposé : un stock de grain par ville tenu par l'économie, ou le convoi seul en attendant.
