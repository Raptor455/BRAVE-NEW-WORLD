# V191 à V200 · Confier une mission à un général

## Essai en campagne

Commencer le 1er mars 1607 avec la France en mode Couronne solo. Sélectionner Sully, puis ouvrir **Missions** avec **W**. Choisir un ordre et confirmer. **Voir la cible** rapproche la caméra. Fermer le volet avec Échap conserve la mission. Faire avancer le temps avec Espace.

| Mission | Secteur | Choix du général |
|---|---|---|
| Défendre | Normandie, Picardie ou Île-de-France | Secourir une garnison menacée, puis reprendre les lieux occupés, enfin tenir une position amie. |
| Reconquérir | Même choix régional | Viser les places ennemies par ordre de priorité, puis rester en veille. |
| Sécuriser la Seine | Pont-de-l’Arche, Meulan et Poissy | Secourir ou reprendre les passages de la vallée et garder un passage ami. |

Une mission s'applique à une armée. Un général peut quitter sa garnison sur décision du joueur. Si une marche manuelle est en cours, l'arrêter d'abord. L'aperçu d'une nouvelle marche laisse le mandat actif. Confirmer un trajet valide, ordonner une halte pendant le déplacement ou cliquer sur **Arrêter et reprendre la main** met fin à la délégation. **Changer d’ordre** autorise le remplacement sans passer par la halte.

## Règles et limites

- La cible est réévaluée chaque jour. À priorité égale, le général préfère conserver son objectif et tient compte des autres détachements. Le moteur tente jusqu'à trois itinéraires candidats. En l'absence de passage, il peut attendre. Les marches emploient les règles de trajet des 131 sites secondaires de la V180.
- La diplomatie reste sous le contrôle de la campagne. Les missions ne déclarent pas de guerre. Les armées de l'IA en guerre peuvent intervenir sur les forts et passages à 90 km au plus, si elles sont disponibles. Les marches existantes et les garnisons de l'IA sont préservées. Les choix de position sont locaux, sans coordination générale de toutes les armées.
- Le volet affiche la raison, la cible et la distance à vol d'oiseau. Les vivres et la fatigue suivent les règles existantes. Une mission ne garantit pas un ravitaillement suffisant. Le joueur conserve la responsabilité des batailles. Aucune délégation dans les compagnies ou en coopération.
- Les sauvegardes antérieures démarrent sans mission. La sauvegarde d'un mandat en cours conserve son objectif et le mouvement. Voir aussi [les règles du contrôle territorial](CONTROLE190.md).

## Vérifications reproductibles

Les versions V191 à V194 couvrent l'évaluation quotidienne, le secours, la reprise et l'intervention des armées IA. Les V195 à V198 ajoutent les missions régionales et fluviales, le volet de commandement et la priorité manuelle. Les V199 et V200 concernent la persistance et les essais.

Dans Studio, utiliser `bnw.cmd test lot --fichiers prototypes/campagne31/outils/missions200.cjs`. Le validateur Node place notamment une armée anglaise dans le secteur de Caen et compare la paix et la guerre. Le parcours Godot `essai_200` vérifie les ordres par le volet puis observe la reconquête. La présence anglaise à Caen et l'occupation initiale de Bretteville sont des conditions d'exercice réservées au profil de test. Cette pression simulée cesse à la chute de Caen. Le portable n'inclut pas les scripts d'exercice. Les campagnes longues et l'équilibrage sur les autres couronnes restent à éprouver.
