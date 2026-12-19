extends RefCounted

# Commandes du domaine « couronne ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).
# Le joueur parle au nom de la couronne qu'il a prise ; l'ordinateur sous le nom
# « ia » ou « ia:<couronne> », par les mêmes commandes.

const TYPES := {
	"prendre_couronne": preload("res://commandes/couronne/prendre_couronne.gd"),
	"signer_acte": preload("res://commandes/couronne/signer_acte.gd"),
	"decider_marche": preload("res://commandes/couronne/decider_marche.gd"),
	"acte_de_ville": preload("res://commandes/couronne/acte_de_ville.gd"),
	"acte_de_la_maison": preload("res://commandes/couronne/acte_de_la_maison.gd"),
	"acte_du_tresor": preload("res://commandes/couronne/acte_du_tresor.gd"),
	"batir_en_ville": preload("res://commandes/couronne/batir_en_ville.gd"),
}
