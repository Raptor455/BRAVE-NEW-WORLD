extends RefCounted

# Commandes du domaine « diplomatie ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).
# Le joueur ou l'IA parle au nom d'une couronne (« par ») ; l'IA donne ses ordres
# sous le nom « ia », par les mêmes commandes que le joueur.

const TYPES := {
	"declarer_guerre": preload("res://commandes/diplomatie/declarer_guerre.gd"),
	"proposer_paix": preload("res://commandes/diplomatie/proposer_paix.gd"),
	"proposer_alliance": preload("res://commandes/diplomatie/proposer_alliance.gd"),
	"rompre_alliance": preload("res://commandes/diplomatie/rompre_alliance.gd"),
	"repondre_proposition": preload("res://commandes/diplomatie/repondre_proposition.gd"),
	"proposer_traite": preload("res://commandes/diplomatie/proposer_traite.gd"),
	"repondre_traite": preload("res://commandes/diplomatie/repondre_traite.gd"),
	"denoncer_traite": preload("res://commandes/diplomatie/denoncer_traite.gd"),
	"embargo": preload("res://commandes/diplomatie/embargo.gd"),
	"ambassade": preload("res://commandes/diplomatie/ambassade.gd"),
	"ligue": preload("res://commandes/diplomatie/ligue.gd"),
}
