extends RefCounted

# Commandes du domaine « mer ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"mer_naviguer": preload("res://commandes/mer/naviguer.gd"),
	"mer_embarquer": preload("res://commandes/mer/embarquer.gd"),
	"mer_debarquer": preload("res://commandes/mer/debarquer.gd"),
	"mer_etablir_route": preload("res://commandes/mer/etablir_route.gd"),
	"mer_acheter": preload("res://commandes/mer/acheter.gd"),
	"mer_poursuivre": preload("res://commandes/mer/poursuivre.gd"),
	"mer_rencontre": preload("res://commandes/mer/rencontre.gd"),
	"mer_reparer": preload("res://commandes/mer/reparer.gd"),
}
