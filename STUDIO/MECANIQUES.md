# Mécaniques et parcours de référence

## Développement V111–120

F8 dans une campagne de couronne en solo ouvre huit dossiers. Les ordres passent par un aperçu puis une signature. Le moteur recalcule les coûts et refuse la répétition d’un formulaire périmé. Les flèches changent de dossier et la molette tourne les pages. La carte des marchés indique les extrémités des flux économiques. La route de marche et le courant marin suivent leurs propres calculs.

Contrôler les ordres via [le parcours de conseil](../prototypes/campagne31/outils/valider-couronnes120.cjs), [les captures en jeu](../prototypes/campagne31/outils/essai_120.gd) et [les salons à deux](../prototypes/campagne31/outils/valider-salon119.cjs). Les fiches des lots indiquent les hypothèses de simulation.

La [notice V110](../prototypes/campagne31/JOUER.txt) donne les commandes détaillées. L’[audit des 41 mécaniques](../prototypes/campagne31/PARITE-V101.md) distingue 14 parcours observés, 16 partiels, 10 accès et 1 écart. Un accès atteste l’existence d’un écran. Un parcours observé peut provenir d’un essai de simulation. Ces comptes ne donnent aucun pourcentage de migration.

## Choisir une situation en solo

- **Couronne**. F4 permet de choisir France, Angleterre, Espagne, Provinces-Unies ou Portugal. F3 présente les objectifs et le classement. Chaque objectif national vaut 20 points. La partie française de référence commence à Paris le 1er mars 1607, en pause.
- **Québec guidé**. F4 puis F6. Le 3 juillet 1608, conduire Champlain, fonder, ravitailler et négocier avant l’hiver. Le [parcours du printemps 1609](../prototypes/campagne31/outils/essai_hiver100.gd) sert de contrôle.
- **Capitaine**. F4 puis F7 pour la maison, la carrière et les contrats. La création et la reprise sont documentées. Une succession privée complète reste à valider.

## Décisions à rejouer en France

| Commande | Décision et conséquence à contrôler |
|---|---|
| E, clic droit, U | Depuis Sully à Paris, comparer la distance directe à la route proposée. La marche forcée gagne 25 % de vitesse et accroît l’usure de 50 %. Vérifier les étapes et le journal après confirmation. |
| G puis V | Examiner les moulins de Paris. Signer engage 60 or et ouvre le chantier. Vérifier la ville après le retour à la carte. Échap avant signature laisse le trésor intact. |
| F7 puis Comptes et impôts | Comparer les trois taux et trier les villes par ordre cible. Seul « Signer l’édit » change le taux. L’ordre évolue progressivement. [Essai des comptes](../prototypes/campagne31/outils/essai_comptes110.gd). |
| G puis Cours d’Europe | Examiner avec le Portugal une neutralité de 24 puis 60 mois. Comparer le don avant de confirmer. [Essai diplomatique](../prototypes/campagne31/outils/essai_cours109.gd). |
| N puis Grand large | À Brest, comparer autonomie et durée vers Port-Royal. Un changement de mode s’applique immédiatement. Le voyage exige confirmation. [Essai de traversée](../prototypes/campagne31/outils/essai_haute_mer.gd). |
| B | Sans siège, un exercice limite les pertes au scénario. Une rencontre de campagne reporte les conséquences sur la partie. [Contrôle de rencontre](../prototypes/campagne31/outils/essai_rencontre.gd). |
| F5, F9, F2 | Créer un point, reprendre puis examiner le secours et les archives. Comparer date, pays, trésor et ordres actifs. Une archive de campagne ne transporte pas le journal local du point F5. |

En coopération, l’hôte garde l’horloge. Les commandes F3, F4, F6 et F7 sont réservées au solo. Consulter les [limites de couverture](BUGS-CONNUS.md) avant de promettre un parcours à deux.
