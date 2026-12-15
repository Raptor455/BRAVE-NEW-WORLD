# V111–120 · Le poids des Couronnes

Édition de développement Godot 120.0.0. Le jeu de référence avant le cycle est la V110. La campagne conserve ses règles de calcul et ses archives, auxquelles s’ajoutent les engagements du nouveau conseil.

## Première partie

Choisir France en solo avec F4. Le 1er mars 1607, laisser le temps en pause et ouvrir **Couronne · F8**. Les flèches changent de dossier. La molette permet de parcourir les listes. Un premier clic prépare la signature et Échap l’annule. Un deuxième clic sur le même ordre le confirme. Le moteur vérifie la sélection et l’état de la partie.

| Dossier | À essayer | Effet à suivre |
|---|---|---|
| V111 · Trésor | Comparer un emprunt court et un emprunt long | Au départ français observé, 360 or à 5 % coûtent six mensualités de 63 or. Un impayé se reporte. Les projections à douze mois supposent les prix du prochain marché et excluent les arrivages irréguliers. |
| V112 · Provinces | Comparer Paris et Lyon, modifier le taux local, financer un comptoir ou une spécialisation | Le taux fort augmente la recette de 20 % et abaisse l’ordre cible de douze points. La prospérité synthétise la population, l’ordre et la recette. Un siège, un pillage ou une occupation récente la diminuent. |
| V113 · Convois | À Paris, choisir le chef à ravitailler et vérifier le manque avant d’expédier un chariot | Le stock est débité au départ. La consigne automatique et le risque d’interception suivent les règles de la campagne. |
| V114 · Commerce | Examiner les marchandises, la carte des échanges et une cour commerciale | Donner la priorité à une place, proposer un accord ou couper les échanges. Les traits représentent les liaisons prévues à la clôture. |
| V115 · Escadres | Comparer le cap de Brest vers Port-Royal et les escales | L’usure réduit la vitesse, de deux points par clôture en mer ou dix en tempête, jusqu’à trente. Réparer au port ou réserver son or. L’IA tient compte de sa réserve avant de réparer. |
| V116 · Régiments | Consulter les hommes de Sully, leur historique et leur tenue | L’exercice donne un point d’expérience et fatigue l’armée de quatre points. Le repos coûte quinze or. La cohésion affichée est une estimation. |
| V117 · Ambassades | Envoyer une mission au Portugal en paix | Le départ coûte soixante or. Après trois clôtures en paix, la cour reçoit un souvenir qui améliore opinion et confiance puis s’atténue. En guerre, comparer la paix sur les positions actuelles à la première revendication disponible. |
| V118 · Colonies | F4, Québec, F6, fonder Beauport puis ouvrir F8 | Choisir une gestion directe, des achats de secours ou la vente d’un mois de vivres quand trois mois sont en réserve sans déficit. La guerre locale suspend les mandats. |
| V119 · À deux | Utiliser le [guide des salons](bilan-v119.md) avec deux éditions identiques | Les clients partagent la date. L’hôte conserve l’horloge. Le lanceur et le paquet Godot doivent être mis à jour ensemble. |
| V120 · Intégration | Recharger un point, comparer les décisions avec les paiements et le journal | Contrôler les engagements enregistrés, les refus d’ordres anciens et l’évolution après une clôture. |

## Vérification et limites

Sur le même départ français sans intervention, après 1 800 jours simulés, le Portugal possède 158 navires avec le nouveau réglage contre 242 auparavant. Cette comparaison porte sur deux trajectoires de cinq ans. Elle ne valide pas encore l’équilibre jusqu’en 1713. La trajectoire longue initiale utilise les règles antérieures au réglage naval.

Dans le scénario de France partagée, un essai sur deux clients locaux a repris le point F5 du 2 mars 1607 et fait avancer la campagne au 3 mars. L’hôte crée un nouveau salon et réattribue les chefs. Les points absents, altérés, étrangers ou sans chefs disponibles sont refusés.

Une trajectoire accélérée sans ordre français a révélé une flotte portugaise de 242 bâtiments en 1612. La vérification des achats de l’IA compte désormais les transports et les coques en chantier. Pour une commande automatique, le plafond proposé est de dix navires par port, avec un minimum de trente et un maximum de 170. Trois mois d’entretien du lot et des commandes en attente doivent rester disponibles en plus de la réserve ordinaire. Ce réglage expérimental ne retire aucun navire existant et ne limite pas les achats du joueur.

Les essais Godot utilisent des profils jetables hors écran en 1600 × 900. Les captures de référence concernent Paris le 1er mars 1607 à ×3 et le départ guidé de Québec du 3 juillet 1608, avec fondation à Beauport le 5 juillet. La première série montre une campagne neuve. Les essais de stock vide, de tempête et de rupture de trésorerie emploient aussi des situations préparées.

Les huit dossiers sont réservés aux couronnes en solo. Les estimations et la synthèse d’ordre ne remplacent pas la simulation mensuelle. Les salons n’ont pas été validés sur deux machines physiques, sur Internet, ni en commande tactique simultanée. Le détail des expériences est dans les [passations](../../STUDIO/passations/). La publication stable suppose une validation séparée.
