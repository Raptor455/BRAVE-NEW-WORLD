extends RefCounted

# Signer un acte du gouvernement : {puissance, action}, action parmi privilege0,
# privilege1, privilege2, lever, convoquer, train_normal, train_rapide, train_reserve.
# Le refus est celui de la règle (Couronne.signer) ; un refus ne change rien.

const Couronne = preload("res://simulation/couronne.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("puissance") is String and d.get("action") is String):
		return "Commande mal formée"
	if not Couronne.commande_par(monde, c.joueur, d.puissance):
		return "Cette couronne n'est pas la vôtre"
	# Essai sur une copie : signer() ne change pas le royaume qu'on lui donne.
	return Couronne.signer(Couronne.royaume(monde, d.puissance), d.action,
		Couronne.mois(monde), Couronne.Economie.caisse(monde, d.puissance)).refus

static func executer(monde, c) -> void:
	Couronne.signer_acte(monde, c.donnees.puissance, c.donnees.action)
