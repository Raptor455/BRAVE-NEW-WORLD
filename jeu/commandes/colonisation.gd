extends RefCounted

# Commandes du domaine « colonisation ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"fonder": preload("res://commandes/colonisation/fonder.gd"),
	"livrer_vivres": preload("res://commandes/colonisation/livrer_vivres.gd"),
	"accueillir": preload("res://commandes/colonisation/accueillir.gd"),
	"palissade": preload("res://commandes/colonisation/palissade.gd"),
	"batir_fort": preload("res://commandes/colonisation/batir_fort.gd"),
}
