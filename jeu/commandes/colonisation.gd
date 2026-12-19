extends RefCounted

# Commandes du domaine « colonisation ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"fonder": preload("res://commandes/colonisation/fonder.gd"),
	"livrer_vivres": preload("res://commandes/colonisation/livrer_vivres.gd"),
	"accueillir": preload("res://commandes/colonisation/accueillir.gd"),
	"palissade": preload("res://commandes/colonisation/palissade.gd"),
	"batir_fort": preload("res://commandes/colonisation/batir_fort.gd"),
	"lever": preload("res://commandes/colonisation/lever.gd"),
	"fonder_colons": preload("res://commandes/colonisation/fonder_colons.gd"),
	"rejoindre": preload("res://commandes/colonisation/rejoindre.gd"),
	"explorer": preload("res://commandes/colonisation/explorer.gd"),
	"mandat": preload("res://commandes/colonisation/mandat.gd"),
	"abandonner_chantier": preload("res://commandes/colonisation/abandonner_chantier.gd"),
	"possession": preload("res://commandes/colonisation/possession.gd"),
}
