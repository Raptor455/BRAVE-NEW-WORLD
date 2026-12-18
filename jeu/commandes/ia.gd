extends RefCounted

# Commandes du domaine « ia ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).
# L'ordinateur passe par les mêmes commandes que le joueur.
# Temps 1 : confier_mission.gd et reprendre_commandement.gd sont écrits et testés,
# mais pas encore exposés. Ils le seront au temps 2, quand le registre des armées
# (domaine troupes) permettra de vérifier que l'armée existe et appartient au joueur.

const TYPES := {
}
