extends RefCounted

# Ouvrir un comptoir : {lieu}, 80 or, au nom de la couronne du joueur.

const Commerce = preload("res://simulation/commerce.gd")
const Commun = preload("res://commandes/commerce/commun.gd")

static func refus(monde, c):
	return Commerce.refus_comptoir(monde, Commun.camp(monde, c.joueur), c.donnees)

static func executer(monde, c) -> void:
	Commerce.ouvrir_comptoir(monde, Commun.camp(monde, c.joueur), String(c.donnees.lieu))
