extends RefCounted

# Commandes du domaine « troupes ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"lever_regiment": preload("res://commandes/lever_regiment.gd"),
	"faire_un_exemple": preload("res://commandes/faire_un_exemple.gd"),
	"verser_prime": preload("res://commandes/verser_prime.gd"),
	"accorder_conges": preload("res://commandes/accorder_conges.gd"),
	"etat_major": preload("res://commandes/etat_major.gd"),
	"service": preload("res://commandes/service.gd"),
	"garnison": preload("res://commandes/garnison.gd"),
	"atelier_modele": preload("res://commandes/atelier_modele.gd"),
	"lever_modele": preload("res://commandes/lever_modele.gd"),
	"genie": preload("res://commandes/genie.gd"),
}
