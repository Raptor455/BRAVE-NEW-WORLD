extends RefCounted

# Commandes du domaine « nations ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"nations_visite": preload("res://commandes/nations_visite.gd"),
	"nations_traite": preload("res://commandes/nations_traite.gd"),
}
