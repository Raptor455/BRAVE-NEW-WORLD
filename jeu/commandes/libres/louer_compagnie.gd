extends RefCounted

# Engager une compagnie libre (mode pays, bloc 233) : {armee} arrêtée dans une ville
# de la couronne. 68 or ; la compagnie forme une armée autonome à côté d'elle.

const Libres = preload("res://simulation/libres.gd")
const Couronne = preload("res://simulation/couronne.gd")

static func refus(monde, c):
	if not c.donnees.get("armee") is String:
		return "Commande mal formée"
	var pays := Couronne.puissance_du_joueur(monde, c.joueur)
	if pays == "":
		return Libres.TEXTES.pays
	return Libres.refus_louer(monde, pays, c.donnees.armee)

static func executer(monde, c) -> void:
	Libres.louer(monde, Couronne.puissance_du_joueur(monde, c.joueur), c.donnees.armee)
