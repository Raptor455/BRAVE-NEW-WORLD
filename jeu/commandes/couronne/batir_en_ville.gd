extends RefCounted

# Ouvrir un chantier dans une ville de la couronne : {puissance, lieu, batiment}
# (marche, port, greniers, temple). Le refus est celui de la règle
# (couronne_batiments.gd) ; un refus ne change rien.

const Couronne = preload("res://simulation/couronne.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("puissance") is String and d.get("lieu") is String and d.get("batiment") is String):
		return "Commande mal formée"
	if not Couronne.commande_par(monde, c.joueur, d.puissance):
		return "Cette couronne n'est pas la vôtre"
	return Couronne.refus_batir(monde, d.puissance, d.lieu, d.batiment)

static func executer(monde, c) -> void:
	var d: Dictionary = c.donnees
	Couronne.batir(monde, d.puissance, d.lieu, d.batiment)
