extends RefCounted

# Commandes du domaine « buts » : chaque type pointe vers un script qui déclare
# refus(monde, c) et executer(monde, c).

const TYPES := {
	"buts_choisir": preload("res://commandes/buts/buts_choisir.gd"),
}
