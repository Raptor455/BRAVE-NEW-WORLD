# Diplomatie et guerres des couronnes

Fil D de la vague 3 Godot. Règles pures dans `jeu/simulation/diplomatie.gd` (textes dans `diplomatie_textes.gd`), commandes dans `jeu/commandes/diplomatie/`, guerres historiques dans `jeu/donnees/1607/guerres.json`, test `jeu/tests/test_diplomatie.gd`.

Sources : bloc 166 (diplomatie européenne, base retenue par l'inventaire), bloc 171 (cours d'Europe, fondu dans 166), `puissances.json` (relations de 1607).

## Ce que fait le domaine

- **Relations** entre deux couronnes : paix (par défaut), alliance, guerre. Une **trêve** (date de fin, nom) suit toute paix pendant cinq ans (1 800 jours).
- **Union des couronnes** : l'Espagne et le Portugal ont le même roi jusqu'à l'hiver 1640 (jour 12 150). Ni guerre ni rupture entre eux, ils entrent en guerre ensemble. À l'échéance, un Portugal de l'ordinateur reprend son indépendance (Restauration) et l'Espagne reçoit un motif daté de dix ans pour le soumettre ; un Portugal joué garde l'union jusqu'à ce qu'il décide (commande à venir).
- **Déclaration de guerre** : toujours possible hors union, mais payée en réputation (sur 100, départ 50) selon le motif : rien avec un motif reconnu, −5 pour un simple litige de frontière, −15 sans motif (les cours se méfient trois ans : pas d'alliance), −25 en rompant une trêve, −30 contre un allié (méfiance cinq ans).
- **Renforts** : la couronne qui partage le roi de l'attaqué le suit toujours ; ses alliés de l'ordinateur entrent en guerre s'ils n'ont ni trêve ni alliance avec l'agresseur et aucune autre guerre contre une couronne. Le partenaire d'union de l'agresseur le suit aussi. Ces guerres sont **liées** à la première : quand elle finit, elles finissent entre ordinateurs, et aussi pour un joueur qui n'a fait que suivre la couronne qui partage son roi. À la Restauration, le cadet fait la paix dans les guerres où il n'avait fait que suivre.
- **Paix négociée** : termes = villes qui changent de main et indemnité en or. L'ordinateur juge (`juge_paix`) : valeur des villes (10 + 8 × taille, ×1,5 pour ses villes de 1607, ×1,2 s'il les cède), or / 15, lassitude (8 par an, 30 au plus), rapport des forces, autres ennemis (+10 chacun), buts de guerre atteints (+15) ou encore tenus (−8 par ville), et −12 « on ne traite pas sans raison ». Accepté si la somme est positive ou nulle. Une démarche par mois entre deux couronnes. L'indemnité va de −1 000 à 1 000 (table du bloc 166) ; elle sera bornée par le trésor et versée au temps 2.
- **Alliance** : l'ordinateur accepte si les cours ne se méfient pas de vous, et si son regard (bloc 171) donne opinion ≥ 22, confiance ≥ 56, sans changement de relation depuis 90 jours ; sinon seulement contre un ennemi commun, après 60 jours de paix (bloc 021) ; jamais si confiance < 30 ou danger ≥ 75. Pas de rupture d'alliance entre deux couronnes qui ont le même roi.
- **Regard d'une cour** (bloc 171) : opinion, confiance, danger, attitude (Alliée, En guerre, Alarmée, Hostile, Favorable, Méfiante, Ouverte), selon le rival désigné de chaque cour, les forces, les revendications, les traités, le commerce et les souvenirs qui s'effacent.

## Guerres historiques de 1607 à 1615

Rangées dans `guerres.json` (données lisibles, textes en français). Chaque événement passe une fois, à sa date (`quotidien`). Une couronne jouée par un joueur n'est ni jetée en guerre ni forcée à la paix par l'histoire.

| Date | Événement | Effet |
|---|---|---|
| départ | suspension d'armes d'avril 1607 | trêve Espagne–Provinces-Unies jusqu'au 9 avril 1609 |
| 25 mars 1609 | succession de Clèves-Juliers | fait noté |
| 9 avril 1609 | trêve de Douze Ans | trêve Espagne–Provinces-Unies jusqu'au 9 avril 1621 |
| 14 mai 1610 | assassinat d'Henri IV | fait noté |
| 28 juillet 1610 | siège de Juliers | Provinces-Unies et France contre l'Empereur, théâtre Aix-la-Chapelle et Cologne |
| 1er septembre 1610 | Juliers capitule | paix |
| 4 avril 1611 | guerre de Kalmar | Danemark contre Suède |
| 20 janvier 1613 | paix de Knäred | paix |
| 1er septembre 1614 | guerre de Montferrat | Espagne contre Savoie, théâtre Asti et Verceil |
| 12 novembre 1614 | traité de Xanten | fait noté |
| 21 juin 1615 | paix d'Asti | paix |

Une guerre contre un État neutre (Empereur, Savoie) n'existe que par un événement et porte un **théâtre** : les sièges et l'IA (temps 2) ne combattront que là. Jülich n'est pas sur la carte : Aix-la-Chapelle et Cologne sont les lieux les plus proches.

## Faveur de la compagnie auprès de chaque royaume

Décision de Baptiste du 16 décembre : la faveur monte avec les contrats remplis et avec les actions faites en faveur d'un royaume, même sans contrat. Elle est rangée par compagnie et par couronne, de −10 à +10.

- Contrat réglé (`contrat_regle`) : le gain vient du domaine compagnie, sur la même échelle que son « appui » : +1 contrat local, +2 ou +3 commission, négatif en cas d'échec ou de rupture.
- Action sans contrat (`action`) : une victoire ou une place prise contre une couronne lui coûte 2 points de faveur, et chaque couronne en guerre contre elle en gagne 1.
- Un an sans changement : un point de moins vers zéro, au premier du mois.
- Niveaux : hostile (−5 et moins), méfiante (moins de 0), neutre (0 et 1), estimée (2 à 4), favorite (5 et plus).

## Choix faits (petits, réversibles)

- La trêve de Douze Ans finit à sa vraie date (9 avril 1621, jour 5 078) et non au 1er mars 1621 comme l'ancien jeu ; l'armistice de 1607 (« suspension d'armes », féminin pour les textes « la … ») est une trêve à part jusqu'en 1609.
- Les motifs reconnus du temps 1 sont les motifs datés et le secours d'un allié en guerre. Les revendications, villes perdues et frontières viendront de l'IA et des sièges (temps 2).
- L'ordinateur et le joueur passent par les mêmes commandes ; l'ordinateur signe « ia ». Les maîtres des couronnes (`maitres`) seront remplis par le mode couronne.
- Les ligues, neutralités et embargos du bloc 171 ne sont pas portés (l'inventaire demande trois clauses au plus : à reprendre avec le mode couronne).

## Écarté

- L'appel d'un allié joué (30 jours pour répondre) et la Restauration décidée par un Portugal joué (commande à ajouter : sans elle, un Portugal joué reste dans l'union) : à faire avec l'écran de diplomatie (fil EG).
- L'entrée en guerre d'un allié de l'agresseur qui réclame des villes à l'attaqué : elle dépend des objectifs de l'IA (fil IA).
- La guerre de Pologne et de Suède, la crise des princes en France (1614-1616) : États absents de la carte ou affaire intérieure.

## Décidé par Baptiste (17 décembre 2026, « parfait »)

1. **Effets de la faveur.** Une seule valeur, la faveur, que le domaine compagnie lit et alimente (à la place de son « appui »). Hostile : ce royaume ne vous offre plus de contrat. Estimée : primes de prestige. Favorite : contrats proposés en premier et +10 % de prime.
2. **Guerres de l'IA.** De 1607 à 1615, aucune guerre entre couronnes en dehors des événements historiques ; après 1615, l'IA reprend ses objectifs (bloc 161).
3. **Histoire et couronnes jouées.** Les événements historiques épargnent une couronne jouée.

## Temps 2 : branchement dans la partie

Fait (PR temps 2) :
- `pas(monde)` traite chaque jour entier franchi par le domaine temps (qui joue avant) : guerres historiques à leur date, fin des trêves et de l'union, érosion de la faveur. Une sauvegarde sans diplomatie complète est refusée (`verifier_donnees`).
- Lecture pour les autres domaines et les écrans : `relation_de`, `en_guerre_de`, `vue` (format de la vue de l'IA : relations, depuis = jours écoulés depuis le dernier changement, 100 000 pour une paire inchangée depuis 1607, trêves en cours, couronnes jouées, unions), `guerres_en_cours`, `faveurs_de`, `chronique`, et `vue_compagnie(monde, id)` pour l'écran Compagnie (ligne « Faveur des cours », par nom de pays).
- Signalements : `signaler_contrat(monde, compagnie, couronne, gain)` pour le domaine compagnie, `signaler_action(monde, compagnie, contre)` pour la bataille et les sièges.

Fait depuis (rattrapage V250, D1) : forces réelles et villes en jeu dans le jugement de la paix, indemnité versée et bornée par la caisse, villes cédées, appel d'un allié joué. Reste : commande de Restauration, revendications de l'IA dans les motifs.

## Paix négociée (bloc 166 : deVilles, deSigner)

- `villes_en_jeu(monde, a, b)` : villes que l'un tient et que l'autre tenait en 1607, revendications de la table de l'IA dont l'année est échue, buts de guerre de l'IA ; jamais une capitale.
- `contexte_paix` remplit `juge_paix` : forces (`force` : régiments au prix de leur type au prorata des hommes, plus 60 × (1 + taille) par ville tenue, comme `pwForce`), villes, buts, ennemis, union.
- `proposer_paix {par, contre, or, villes {ville: couronne}}` : l'ordinateur juge ; une couronne jouée reçoit une proposition. `signer_paix` cède les villes par la carte et verse l'indemnité dans la limite de la caisse. `plafond_indemnite` : par centaines, 0 à 1 000, dans la caisse (table de l'écran V250).

## Cours d'Europe (bloc 171, `diplomatie_cours.gd`)

État dans `monde.etat.diplomatie.cours` (refait au premier pas d'une partie qui ne l'a pas).
- **Traités** : clauses `base()` (12 mois, commerce) ; durées 6, 12, 24, 60 mois ; ports, neutralité, marchandise et lots, don (≤ 1 000), subsides (≤ 30/mois), prêt ou emprunt (≤ 500, dette +10 %). `impossible`, `evaluer` portés tels quels (références `cours.json`, 57 cas). L'ordinateur signe aussitôt s'il accepte ; une couronne jouée reçoit une offre de 30 jours (accepter, refuser, retirer). Chaque clôture règle subsides et mensualités ; trois retards ou une dette à l'échéance = défaut, crédit suspendu cinq ans. Dénoncer : le débiteur rembourse le solde, audience dans 90 jours. La guerre rompt le traité. La neutralité interdit guerre et alliance.
- **Embargo** : décrété ou levé ; aucun traité tant qu'il dure ; souvenir −14/−9.
- **Ligues défensives** : rejoindre si la cour visée menace (danger ≥ 45) et qu'on est en paix sans trêve ni neutralité avec elle ; les membres secourent celui qu'elle attaque.
- **Ambassade** : 60 or, retour à la troisième clôture, souvenir +12/+8 pendant trois ans ; la guerre l'interrompt.
- **Souvenirs** : guerre, alliance, rupture, paix, embargo, traités, secours ; ils entrent dans le regard de la cour (`regard_cour`).
- **L'ordinateur** chaque mois : ligues et embargos selon la menace, une audience par trimestre (subsides contre le rival d'un voisin, ports pour une cour maritime, accord de 24 mois sinon) ; paix quand la guerre tourne mal (forces < 60 % depuis six mois), alliance contre un ennemi commun (bloc 021). Vers une couronne jouée : une proposition (relance après quatre mois). Entre couronnes de l'ordinateur : seulement après 1615.
- **Appel d'un allié** : l'allié joué de l'attaqué reçoit un appel de 30 jours ; y répondre l'engage dans une guerre liée ; refuser rompt l'alliance, coûte 5 de réputation et un souvenir −22/−30.
- Non porté : les livraisons de marchandises (lots) ne sont pas encore jugées sur les marchés (domaine des marchés non branché) ; la clause existe et se signe.

## Références

```
node outils/regles/diplomatie.cjs            # réécrit jeu/tests/references/diplomatie.json
node outils/regles/diplomatie.cjs --verifier
```

Cinq règles, 68 cas, toutes en mode `code` : date d'une échéance, coût d'une guerre, renforts, jugement d'une paix, regard d'une cour.

```
node outils/regles/cours.cjs                 # jeu/tests/references/cours.json (bloc 171)
node outils/regles/cours.cjs --verifier
```

Quatre règles, 57 cas : clauses, impossibilités, jugement d'une proposition, dette d'un prêt. Partie jouée : `tests/test_cours.gd`.
