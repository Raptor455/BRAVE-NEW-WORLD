extends RefCounted

# Engager une compagnie libre auprès d'un de ses généraux : {bande, general, duree (30 ou 90)}.
# Le trésor de la couronne réserve toute la prime ; une commission à la fois.

const Libres = preload("res://simulation/libres.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Troupes = preload("res://simulation/troupes.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("bande") is String and d.get("general") is String and (d.get("duree") is int or d.get("duree") is float)):
		return "Commande mal formée"
	var pays := Couronne.puissance_du_joueur(monde, c.joueur)
	if pays == "":
		return Libres.TEXTES.pays
	if Troupes.armee(monde, d.general).get("camp", "") != pays:
		return Libres.TEXTES.general
	return Libres.refus_signer(monde, d.bande, d.general, int(d.duree))

static func executer(monde, c) -> void:
	Libres.signer(monde, c.donnees.bande, c.donnees.general, int(c.donnees.duree))
