extends RefCounted

# Commandes du domaine « bataille ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"ordonner_bataille": preload("res://commandes/ordonner_bataille.gd"),
	"trancher_bataille": preload("res://commandes/trancher_bataille.gd"),
}
