extends RefCounted

# Première étape : choisir Champlain, à Québec ({}). L'écran le sélectionne.

const Quebec = preload("res://simulation/quebec.gd")
const Commun = preload("res://commandes/quebec/commun.gd")

static func refus(monde, c):
	var r := Commun.refus(monde, c, 0)
	if r == "" and Quebec.champlain(monde) == "":
		r = Quebec.TEXTES.refus_champlain
	return r

static func executer(monde, _c) -> void:
	Quebec.choisir(monde)
