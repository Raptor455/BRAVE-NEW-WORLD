# Des régiments et des hommes • V170

Jouer une Couronne en solo, scénario 1607. Appuyer sur F10, sélectionner une ligne dans Régiments et ouvrir Livret du régiment. Les flèches à gauche passent d’une armée à l’autre. Régiment suivant change de livret dans l’armée. Régiments revient à la ligne consultée. Survoler un texte écourté ou agrandir avec F11.

## Audit V161 et décisions de conception

| Règle historique dans src/campagne | Adaptation dans Godot |
| --- | --- |
| 020 et 031, arrivée des recrues, déplacement des renforts | Conserver les files, délais et coûts du jeu. Marquer la ville réelle lors de la création de l’unité, même si elle doit rejoindre une autre colonne. |
| 047 et 072, expérience et régiments légendaires | Conserver les trois chevrons, les seuils de gloire et les hauts faits existants. Le livret ajoute une immatriculation, les circonstances d’une bataille et des citations. |
| 048, 055 et 056, rivalités, corps, carrières et jalousie | Rendre lisibles les traits et conflits. La fidélité affichée vaut 100 moins la jalousie. Les promesses utilisent ce même mécanisme. |
| 053, fatigue, mutineries et désertions | Conserver la perte de 0,3 % par jour pendant une mutinerie. Exposer la prime historique au lieu de prélever des pertes supplémentaires. |
| Prototypes expeditions116 et commandement150 | Conserver les pertes consignées et le fonds de remplaçants. Le livret suit l’objet régiment, même après transfert et reprise. |

## Essai en France

- **V162–163.** À Paris, ouvrir le premier régiment de Sully. Un exercice coûte 15 or, ajoute un point d’expérience et fatigue toute l’armée de 5. Un exercice par mois et par régiment en ville amie, jusqu’à 2 XP. Les seuils suivants restent à 6 et 12. Avec un chevron et au moins une victoire, la première citation rend 4 de moral à l’armée. Le livret affiche les douze événements récents. Les totaux et les hauts faits historiques sont séparés. Pour les unités déjà présentes dans une ancienne sauvegarde, la ville d’origine reste inconnue.
- **V164–165.** Dans Officiers, nommer un second et sélectionner son corps. Promettre un grade retire jusqu’à 15 de jalousie. La promotion avant la troisième clôture donne 4 de moral au nouveau commandement. Une promesse rompue ajoute 30 de jalousie. L’engagement est unique. Détacher ne vaut pas promouvoir. La rivalité de deux chefs voisins reste distincte des ambitions du second.
- **V166.** Comparer les villes de levée. La capitale donne 1 XP aux nouvelles recrues. Les ports ont priorité sur cette règle. À la clôture, la présence d’un régiment de la ville donne à l’armée 4 de fatigue en moins au port ou 2 de moral en province. Un seul effet par armée au repos en ville amie. Ces trois traditions sont des choix de jeu à équilibrer.
- **V167.** Missions puis Discipline montre fatigue et risque de mutinerie. Si les conditions sont réunies, 20 or de congés rendent 5 de moral et retirent jusqu’à 12 de fatigue une fois par mois. La prime des mutins utilise le prix du moteur.
- **V168.** Dans Réserves, mobiliser puis déléguer. Servir en premier privilégie cette armée, puis les moins sûres selon le moral. Dans le livret, la priorité du régiment intervient avant la proportion des manquants. Le stock est payé une fois et demeure commun.
- **V169.** Dans Missions, choisir Initiative du chef. Un chef disponible et à l’arrêt réévalue la situation chaque clôture. Selon sa prudence, sa fatigue, son moral et les vivres, il choisit repos en ville, reconnaissance ou attente. Il n’engage aucune dépense et ne décide pas des guerres ou des destinations. Révoquer pour reprendre la main.
- **V170.** L’interface utilise le volet V160 et les enseignes disponibles. Le rendu DA-M03 appartient à un chantier indépendant.

## Contrôles

Exécuter `bnw.cmd test lot --fichiers prototypes/campagne31/outils/commandement150.cjs prototypes/campagne31/volet160.gd`. Le test de simulation utilise des situations contrôlées pour les déficits, la fidélité, les échéances et les mutineries. La levée de Paris et le siège de Chambéry utilisent le calendrier du jeu. Le parcours Godot enregistre les captures et le bilan dans le profil isolé. Le résultat de l’assaut varie. Aucune victoire n’est garantie.
