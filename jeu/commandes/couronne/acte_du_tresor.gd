extends RefCounted

# Signer un acte du trésor ou d'une province : {puissance, action, lieu}.
# Trésor : court ou long (emprunt), solder. Province (lieu requis) : taux (fiscalité
# au cran suivant), commerce (comptoir, 50 or). Les travaux passent par decider_marche.
# Le refus est celui de la règle (couronne_tresor.gd) ; un refus ne change rien.

const Couronne = preload("res://simulation/couronne.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("puissance") is String and d.get("action") is String and d.get("lieu", "") is String):
		return "Commande mal formée"
	if not Couronne.commande_par(monde, c.joueur, d.puissance):
		return "Cette couronne n'est pas la vôtre"
	return Couronne.refus_acte_du_tresor(monde, d.puissance, d.action, d.get("lieu", ""))

static func executer(monde, c) -> void:
	var d: Dictionary = c.donnees
	Couronne.signer_acte_du_tresor(monde, d.puissance, d.action, d.get("lieu", ""))
