# Jouer depuis la carte • V160

Campagne d’une couronne, en solo. Le volet de gauche mesure 448 sur les 1 600 unités de largeur du jeu. La carte conserve son échelle. F11 ou la double flèche rétablit le grand registre et met le jeu en pause. Une deuxième pression réduit le registre sans remettre l’horloge en marche.

| Accès | Usage |
| --- | --- |
| F8 | Ouvrir la Couronne. Basculer entre décisions et provinces, intendance et dépôts, marchés et échanges. |
| F10, figurine ou bouton État-major | Voir les régiments du chef choisi. Changer de chef avec les chevrons puis choisir Localiser si nécessaire. |
| Recruter dans la liste des armées | Ouvrir directement les levées. T conserve l’atelier détaillé. |
| Clic sur une ville amie | Dans la fiche, Province ouvre la gestion locale. Avec le volet ouvert, cliquer sur la ville permet de changer de province. |
| Clic sur le montant du trésor | Afficher les finances. G ouvre le grand conseil historique. |
| Sur la carte | Superposer aux lieux connus les liaisons ou points du dossier. Les segments indiquent les relations économiques, pas un trajet praticable. |
| Molette | Feuilleter dans le volet, zoomer sur la carte à l’extérieur. Maintenir la molette pour déplacer la carte. |
| Clic droit sur la carte | Préparer le trajet du chef sélectionné. Entrée confirme, Échap abandonne la proposition. |
| Espace et touches 1, 2, 3 | Pause et vitesses. Le temps reste libre en consultation. En marche, un premier clic sur un ordre met en pause pour actualiser les montants. |
| Flèches gauche et droite | Changer de rubrique. Survol prolongé pour lire les détails et conséquences. |
| Y | Relire les dépêches. Les trois plus récentes peuvent apparaître à droite pendant deux jours de campagne. |

Les grands écrans spécialisés restent accessibles, notamment F7 pour les registres historiques, I pour la revue et G pour le grand conseil. Les ateliers, écrans de bataille, la compagnie libre et le réseau conservent leurs interfaces dédiées.

## Exercice de contrôle

France, 1er mars 1607. Nommer un second à Paris, comparer les armées dans Transferts, passer de Sully à Lesdiguières puis revenir et préparer un trajet vers Orléans. Vérifier le prix avant de confirmer un acte. Voir les tests dans `outils/essai_160.gd` et `outils/essai_150.gd`.

## Commandement rétabli en V150

En solo, choisissez la France en 1607. Mettez en pause, sélectionnez Sully à Paris et ouvrez F8 puis État-major. Une première sélection prépare l’ordre. Cliquez de nouveau sur le même bouton pour le signer. Changer de dossier abandonne la préparation. Les flèches passent au chef suivant ou précédent.

## Un premier exercice

1. Dans Officiers, nommez un second. Sans officier disponible, la nomination locale coûte 70 or. Revenez dans Régiments et glissez une ligne sur le corps voulu. Vérifiez l’affectation avant de la signer. Choisissez une garde parmi les hommes restés sous les ordres directs du chef.
2. Sélectionnez le second. Détacher permet au corps de partir en mission puis de revenir par Transferts. Promouvoir rend le chef indépendant. Pour une réunion, rapprochez les deux armées et immobilisez-les. Le transfert porte sur le régiment indiqué, à changer avec Régiment suivant.
3. Dans Recrutement, comparez les levées disponibles et les modèles de l’atelier. Dans Réserves, achetez 100 remplaçants pour 25 or puis déléguez leur distribution. Les chefs partagent les hommes déjà payés. Une armée en marche attend son retour en ville amie. La délégation ne rachète rien.
4. Dans Missions, choisissez la reconnaissance ou le repos pour déléguer la routine. L’ordre de marche reste indépendant. La marche de nuit gagne en vitesse au prix de fatigue. L’avant-garde ralentit la colonne et limite les surprises.
5. Pour essayer un siège, sélectionnez Lesdiguières à Lyon. Ordonnez une marche sur Chambéry et confirmez le franchissement de la frontière. À l’arrivée, consultez Missions puis Génie et sièges. Vous pouvez proposer une reddition, engager des travaux et donner une consigne sur le sort de la ville. B conserve la conduite du siège.

## Écart avec les mécanismes historiques

Les blocs historiques de src/campagne restent la référence pour les officiers, les corps, les marches, les garnisons, les ateliers et les sièges. Le nouvel adaptateur Godot réutilise leurs règles. Les réserves et doctrines ci-dessous sont des choix d’équilibrage à essayer.

| Étapes | Disponible pour l’essai | Limites |
| --- | --- | --- |
| 131–135 | Registre, affectation par glissement ou bouton, garde, commandement secondaire, détachement, promotion, fusion et cession | Les ordres dépendent de la situation locale. Pas de transfert instantané à distance. |
| 136–140 | Levées, accès à l’atelier existant, réserve, états de service, distinctions, blessures et jalousie | Les titres dépendent des chevrons et des victoires. Ils ne confèrent aucun bonus supplémentaire. Les rivalités utilisent les variables historiques. |
| 141–145 | Marches, éclaireurs, missions mensuelles, garnison, patrouille, matériel, ponts selon le lieu et décisions de siège | Les missions ne pilotent pas toute une campagne. Les cartes et illustrations relèvent du chantier graphique. |
| 146–147 | Tradition nationale, Élan, Ligne ou neutralité. Une réforme par mois. En 1660, le plafond passe de 500 à 1 000 et le débit de 100 à 200 par armée | Un seul palier temporel. Angleterre et Portugal partagent le bonus de moral à l’étranger. |
| 148–150 | Organisation des grandes armées de l’IA en ville amie avec les officiers disponibles. Transmission des corps et de la garde à la bataille. Contrôles de simulation et de parcours | Pas de campagne complète jusqu’en 1713 ni de validation de toutes les situations tactiques. Mode compagnie et réseau exclus de ce nouvel écran. |

## Vérification reproductible

Depuis la racine, lancer `bnw.cmd test lot --fichiers prototypes/campagne31/outils/commandement150.cjs`. Le lot contrôle les cinq couronnes, les ordres périmés, la conservation des hommes, vivres et régiments après sauvegarde, le remplacement mensuel, le multiplicateur français et les données transmises à la bataille. L’essai Godot écrit ses captures et bilan150.json dans le profil temporaire du rapport. Les tests valider-armees.cjs et valider-siege.cjs couvrent séparément les modèles, contrats, marches et le retour de l’assaut.
