extends RefCounted

# Deuxième étape : Champlain, arrivé sur la côte de Beaupré, fonde le poste ({}).
# 120 or, 60 habitants (etFound du bloc 160).

const Quebec = preload("res://simulation/quebec.gd")
const Commun = preload("res://commandes/quebec/commun.gd")

static func refus(monde, c):
	var r := Commun.refus(monde, c, 1)
	return r if r != "" else Quebec.raison_fonder(monde)

static func executer(monde, _c) -> void:
	Quebec.fonder(monde)
