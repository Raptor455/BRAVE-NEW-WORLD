extends RefCounted

# Signer un acte de la maison ou des renseignements : {puissance, page, id, action}.
# page maison : direct, cadet, noces (id = couronne garante), serment, regence ;
# page agents : espion, parler et forcer (id = ordre "0" à "2"), paix. Le refus est
# celui de la règle (couronne_maison.signer) ; un refus ne change rien.

const Couronne = preload("res://simulation/couronne.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("puissance") is String and d.get("page") in ["maison", "agents"]
			and d.get("id", "") is String and d.get("action") is String):
		return "Commande mal formée"
	if not Couronne.commande_par(monde, c.joueur, d.puissance):
		return "Cette couronne n'est pas la vôtre"
	return Couronne.refus_acte_de_la_maison(monde, d.puissance, d.page, d.get("id", ""), d.action)

static func executer(monde, c) -> void:
	var d: Dictionary = c.donnees
	Couronne.signer_acte_de_la_maison(monde, d.puissance, d.page, d.get("id", ""), d.action)
