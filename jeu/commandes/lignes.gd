extends RefCounted

# Commandes du domaine « lignes ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"lignes_depot": preload("res://commandes/lignes/depot.gd"),
	"lignes_acheter": preload("res://commandes/lignes/acheter.gd"),
	"lignes_convoi": preload("res://commandes/lignes/convoi.gd"),
	"lignes_auto": preload("res://commandes/lignes/auto.gd"),
}
