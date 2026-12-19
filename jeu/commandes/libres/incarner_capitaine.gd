extends RefCounted

# Incarner son capitaine (bloc 233, passation) : {armee}, une compagnie louée seule dans
# une ville. Le joueur quitte la couronne, que l'ordinateur reprend ; définitif.

const Libres = preload("res://simulation/libres.gd")
const Couronne = preload("res://simulation/couronne.gd")

static func refus(monde, c):
	if not c.donnees.get("armee") is String:
		return "Commande mal formée"
	var pays := Couronne.puissance_du_joueur(monde, c.joueur)
	if pays == "":
		return Libres.TEXTES.pays
	return Libres.refus_passation(monde, pays, c.donnees.armee)

static func executer(monde, c) -> void:
	Libres.passation(monde, c.joueur, Couronne.puissance_du_joueur(monde, c.joueur), c.donnees.armee)
