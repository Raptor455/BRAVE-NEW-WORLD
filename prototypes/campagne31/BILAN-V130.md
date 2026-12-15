# V121 à V130 · Le conseil du royaume

Édition de développement fondée sur la V120. Objectif de jeu retenu avec le directeur du projet — conduire les campagnes et fixer les priorités du royaume tout en confiant les tâches courantes à des conseillers. Conserver les compagnies jouables pour un prochain cycle.

## Essai en cinq minutes

France, campagne du monde, 1er mars 1607. En pause à Paris, ouvrir F8. Un premier clic prépare un ordre, un deuxième le signe, Échap annule. Les choix de délégation et de marché font partie de la sauvegarde. Les préférences d’affichage restent locales.

| Étape | Choix et effets |
|---|---|
| V121 · Marchés | Comparer les six bassins de la carte atlantique. Chaque port ouvert connu pèse selon sa taille, ses comptoirs et les lots maritimes prévus. Les parts concernent les grandes puissances présentes. Les routes terrestres restent dans les échanges détaillés. |
| V122 · Chartes | Verser 90 or pour confier un bassin à une compagnie civile. Avec un port ouvert et du trafic, la charte verse une fraction des débouchés à la clôture. À partir de 60 % de parts, le monopole augmente le dividende de moitié avant arrondi. La charte reste acquise en cas de perte des ports, sans revenu jusqu’au retour. |
| V123 · Armateurs | Affecter la flotte civile à un seul bassin ou la rappeler. Comparer l’influence prévue avant de signer. Les armateurs suivent les flux maritimes calculés par le marché. Leur présence est abstraite, sans prélèvement sur les navires militaires. |
| V124 · Intendance | Observer les cinq états de ravitaillement, du vert à la famine. Le conseil classe les chefs par urgence. Les ordres directs et les convois déjà envoyés sont conservés. |
| V125 · Dépôts | À court de vivres, l’intendant utilise un dépôt de la couronne accessible dans son rayon. Il débite le stock sur place ou fait partir un chariot vers le chef. Le réseau historique continue de fournir les armées en ligne. Les dépôts sous blocus ou assiégés sont exclus des nouveaux envois délégués. |
| V126 · Hiver | Le seuil passe de 12 à 18 jours en hiver. L’attrition et la production saisonnière restent celles de la campagne. En ville amie, réquisitionner jusqu’à sept jours coûte 15 points d’ordre, une fois par ville et par mois. |
| V127 · Provinces | La politique de paix allège les impôts sous 45 d’ordre et les normalise ailleurs. La politique de recettes ajoute un taux fort dès 70. L’intendant traite une ville par clôture et respecte les réformes déjà signées dans le mois. |
| V128 · Délégation | Choisir un mandat fiscal dans Conseil. La gestion directe fige les taux courants. Dans Intendance, reprendre la main par chef ou déléguer à nouveau. Aucun achat automatique de vivres. |
| V129 · Arbitrages | Au premier mois du cycle annuel, choisir entre les boulangers et les marchands. Au septième mois, préserver les réserves du dépôt, acheter des vivres ou les partager. Les dossiers expirent à la clôture suivante, sans bloquer le temps. |
| V130 · Interface | Basculer entre synthèse et registres détaillés en haut des trois dossiers. La mention Décision sur F8 ouvre l’arbitrage en attente. La simulation revérifie la date, la couronne, la sélection, le solde et les options avant d’exécuter un ordre. |

## Portée et contrôles

F8 reste réservé au solo des cinq couronnes. Les projections du Trésor n’anticipent pas les dividendes variables. Le calcul des ports se limite aux régions connues, les limites des six bassins sont approximatives. Les arbitrages reviennent à dates fixes. L’équilibrage sur un siècle et les parties à deux ne sont pas couverts par ces essais.

Le lot Studio sur `prototypes/campagne31/outils/strategie130.cjs` associe le validateur du moteur et le scénario Godot `essai_130`. Les passages de famine, de réforme, de convoi hors route et de préparation de l’hiver comportent des états préparés. Les captures du 1er mars et du 1er avril proviennent d’un départ ordinaire. Les essais Windows du lanceur nécessitent les machines jetables de la CI.
