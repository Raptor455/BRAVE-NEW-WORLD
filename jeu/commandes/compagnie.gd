extends RefCounted

# Commandes du domaine « compagnie ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"creer_compagnie": preload("res://commandes/creer_compagnie.gd"),
}
