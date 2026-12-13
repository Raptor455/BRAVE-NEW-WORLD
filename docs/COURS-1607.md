# V23 · Les cours d’Europe

Dans la campagne de 1607, ouvrir **Diplomatie → Cours d’Europe**. L’onglet **Puissances et paix** conserve les revendications, les appels des alliés, l’Union ibérique, les trêves et le règlement des guerres.

## Un marché avec la France

Commencer avec l’Espagne. Choisir la France et comparer sa perception du royaume à sa propre perception de la France. Sa rivalité en Flandre et son alliance avec les Provinces-Unies restent en vigueur, même après la signature d’un accord commercial.

[Écran des puissances dans la V22](cours-1607/Diplomatie-V22.jpg) · [Nouvelle audience](cours-1607/Audience.jpg)

![Audience française du 1er mars 1607](cours-1607/Audience.jpg)

La carte donne le point de vue de la cour sélectionnée à gauche. Elle utilise les côtes et les capitales du jeu. Les traits relient les cours et ne représentent pas les routes de fret.

![Réseau français au début de la partie](cours-1607/Carte.jpg)

Dans **Traité**, garder le commerce, cocher la neutralité et choisir 0,5 lot de bois par mois pendant douze mois. Dans l’essai illustré, la cour demande 170 or. **Reprendre ces conditions** ajuste le don, puis **Signer le traité** engage le trésor. Une autre option consiste à raccourcir la durée ou à retirer une clause.

![Demande de compensation de la France](cours-1607/Negociation.jpg)

[Après la signature](cours-1607/Signature.jpg), la caisse espagnole passe de 900 à 730 or. Le 1er avril, la France a livré les 0,5 lot prioritaires. Les marchands financent la cargaison. Le don de la Couronne rémunère l’ensemble des concessions.

![Première livraison du 1er avril](cours-1607/Avril.jpg)

Dans cette partie, l’opinion française passe de −34 à +7, la confiance de 44 à 48 et la menace perçue de 44 à 22. La part des importations est calculée en lots sur les échanges récents, avec une pondération décroissante. Une part de 100 % peut correspondre à de faibles achats extérieurs. L’IA tient aussi compte des volumes rapportés aux besoins.

![Retour à l’audience le 1er avril](cours-1607/Relations.jpg)

## Règles de la V23

- **Accords.** Un accord actif par paire de pays, pour 6, 12, 24 ou 60 règlements mensuels. Le commerce divise les droits par deux. Les contrats passent après les besoins vitaux, avant les réserves ordinaires. Les capacités, sièges, routes, excédents et interdictions d’exportation restent déterminants. Un embargo suspend les trois marchés européens.
- **Neutralité et ports.** La neutralité interdit de s’attaquer directement et de suivre un allié contre le partenaire. L’union de deux couronnes reste prioritaire. L’accès réciproque étend la recherche du port de retour et le ravitaillement côtier aux ports partenaires disponibles.
- **Crédit.** On peut donner de l’or, promettre des subsides, prêter ou emprunter. Les intérêts représentent 10 % du capital sur la durée totale, arrondis au supérieur. Trois échéances impayées ou un solde à terme déclenchent le défaut. Le créancier récupère le disponible. Si le solde reste impayé, le crédit est suspendu cinq ans. Le Conseil affiche les versements prévus hors défaut.
- **Décisions autonomes.** Les sept profils combinent rivalité, priorité de production et propension à prendre des risques. Les cours réévaluent les édits et les réserves chaque mois. Elles étudient chaque trimestre les investissements et les offres selon les finances et les débouchés. Les négociations autonomes privilégient deux ou trois partenaires. Les contre-propositions de l’IA portent sur le don demandé à la signature.
- **Ligues.** Le joueur peut former une ligue à partir de 45 de menace, hors guerre, trêve, neutralité ou alliance avec la cible. Les cours de l’IA peuvent la rejoindre dès 55. Le pacte devient collectif à deux membres. Quand la cible attaque un membre, les partenaires disponibles lui portent secours. Les joueurs reçoivent un appel. Un traité de neutralité peut détacher une cour de la ligue.
- **Mémoire.** Les pertes territoriales, les interventions, les promesses honorées et les ruptures affectent l’opinion et la confiance. Chaque relation conserve jusqu’à douze souvenirs, avec un poids qui décroît sur cinq à vingt années de jeu.
- **Sauvegarde et réseau.** Le registre est créé à la première décision ou clôture mensuelle. Les parties antérieures démarrent sans engagements commerciaux. Entre deux joueurs, une offre expire au bout de 30 jours. L’hôte vérifie le pays, les clauses, les fonds et la réponse. L’invité peut actualiser le registre après confirmation.

## Vérification

Les captures proviennent du jeu en 1600 × 900, Espagne, caméra de départ. La partie du 1er avril a avancé de trente jours avec les règles normales de simulation. Les événements aléatoires peuvent modifier les soldes.

| Contrôle | Objet |
| --- | --- |
| `python3 outils/assembler.py --verifier` | Correspondance des pages et des sources |
| `node outils/controle/controle.js seul=cours` | Contre-offre, trésor, neutralité, sauvegarde, embargo, crédit, défaut, appel de ligue et projection sur 240 mois |
| `node outils/controle/controle.js seul=marches` | Flux, stocks, prévisions et 24 clôtures |
| `node outils/controle/diplomatie1607.js` | Dix contrôles des règles diplomatiques précédentes |
| `node outils/controle/deux-monde.js` | Proposition anglaise acceptée par l’hôte français et synchronisation des registres |
| `node outils/controle/controle.js seul=1607` | Cinq campagnes de 60 jours et bataille de trois minutes |
| `node outils/mesure/equilibre-1607.js fra 1` | Une année complète de simulation avec la France passive |

L’essai jusqu’en 1627 isole les marchés et les cours après le premier mois. Il garde les frontières fixes et exclut ensuite les revenus ordinaires, les mouvements et les batailles. Sur un passage, les six cours non jouées ont investi, les trois édits ont servi, huit ateliers ont été construits et 66 accords ont été signés entre IA. Le premier réglage produisait 280 accords. La projection ne mesure pas l’équilibre d’une campagne militaire de vingt ans.

[Programme validé jusqu’à la V30](PROGRAMME-V23-V30.md)

## Bilan de la vérification locale

Sur Windows avec Node 26, Playwright 1.63 et Chrome en mode sans interface, la vérification de l’assemblage, les essais des cours, des marchés, des dix règles diplomatiques et de la partie locale à deux se sont terminés sans erreur. Le test de campagne a aussi couvert cinq pays pendant 60 jours et trois minutes de bataille pendant le développement. La dernière simulation de 364 jours avec la France passive s’est achevée sans erreur. L’Espagne n’avait plus que 4 or, contre 900 au départ. Un autre essai a atteint zéro. La capacité de sa trésorerie à absorber les retards de convoi reste à surveiller.

Les deux joueurs utilisaient le même ordinateur. La latence sur Internet et une campagne complète jusqu’en 1713 restent à vérifier.
