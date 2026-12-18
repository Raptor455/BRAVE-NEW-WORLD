extends RefCounted

# Détacher des navires : {flotte, navires {type: nombre}} ; ils suivent la flotte de tête.

const Ordres = preload("res://simulation/mer_ordres.gd")

static func refus(monde, c):
	return Ordres.refus_separer(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Ordres.separer(monde, c.donnees)
