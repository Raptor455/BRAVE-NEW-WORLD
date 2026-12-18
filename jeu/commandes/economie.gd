extends RefCounted

# Commandes du domaine « economie ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"fixer_impot": preload("res://commandes/fixer_impot.gd"),
}
