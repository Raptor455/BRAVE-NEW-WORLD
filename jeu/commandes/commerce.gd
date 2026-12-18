extends RefCounted

# Commandes du domaine « commerce ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"commerce_comptoir": preload("res://commandes/commerce/comptoir.gd"),
}
