extends RefCounted

# Commandes du domaine « ia ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).
# L'ordinateur passe par les mêmes commandes que le joueur.
# confier_mission et reprendre_commandement : missions des généraux (touche W).

const TYPES := {
	"confier_mission": preload("res://commandes/confier_mission.gd"),
	"reprendre_commandement": preload("res://commandes/reprendre_commandement.gd"),
}
