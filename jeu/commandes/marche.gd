extends RefCounted

# Commandes du domaine « marche ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"marcher": preload("res://commandes/marcher.gd"),
	"halte": preload("res://commandes/halte.gd"),
	"marche_forcee": preload("res://commandes/marche_forcee.gd"),
}
