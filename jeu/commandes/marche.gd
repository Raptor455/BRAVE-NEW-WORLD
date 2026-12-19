extends RefCounted

# Commandes du domaine « marche ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"marcher": preload("res://commandes/marcher.gd"),
	"halte": preload("res://commandes/halte.gd"),
	"marche_forcee": preload("res://commandes/marche_forcee.gd"),
	"camper": preload("res://commandes/camper.gd"),
	"ordre_de_marche": preload("res://commandes/ordre_de_marche.gd"),
	"embuscade": preload("res://commandes/embuscade.gd"),
	"refuser_bataille": preload("res://commandes/refuser_bataille.gd"),
	"eclaireurs": preload("res://commandes/eclaireurs.gd"),
	"surveiller": preload("res://commandes/surveiller.gd"),
}
