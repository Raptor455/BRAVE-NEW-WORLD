extends RefCounted

# Commandes du domaine « ravitaillement ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"bagages": preload("res://commandes/ravitaillement/bagages.gd"),
	"livraison": preload("res://commandes/ravitaillement/livraison.gd"),
}
