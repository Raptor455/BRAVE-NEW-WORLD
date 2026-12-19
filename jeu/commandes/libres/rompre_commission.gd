extends RefCounted

# Rompre la commission de sa couronne : le reste de la prime revient au trésor.

const Libres = preload("res://simulation/libres.gd")
const Couronne = preload("res://simulation/couronne.gd")

static func refus(monde, c):
	var pays := Couronne.puissance_du_joueur(monde, c.joueur)
	if pays == "":
		return Libres.TEXTES.pays
	if Libres.commission_de(monde, pays).is_empty():
		return Libres.TEXTES.aucune
	return ""

static func executer(monde, c) -> void:
	var pays := Couronne.puissance_du_joueur(monde, c.joueur)
	Libres.fin(monde, Libres.commission_de(monde, pays).bande, false, Libres.TEXTES.rompu)
