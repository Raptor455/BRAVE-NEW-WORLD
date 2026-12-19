extends RefCounted

# Février 1609, les Innus affamés : {donner: bool}. Partager trois unités du
# grenier (+12 d'attitude) ou garder les vivres (−8).

const Quebec = preload("res://simulation/quebec.gd")
const Commun = preload("res://commandes/quebec/commun.gd")

static func refus(monde, c):
	if not c.donnees.get("donner") is bool:
		return "Commande mal formée"
	var r := Commun.refus(monde, c, -1)
	if r == "" and int(Quebec.etat(monde).inn) != 1:
		r = Quebec.TEXTES.refus_question
	return r

static func executer(monde, c) -> void:
	Quebec.repondre_aux_innus(monde, c.donnees.donner)
