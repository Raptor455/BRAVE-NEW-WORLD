extends RefCounted

# Cabotage ou haute mer : {flotte, mode: cote | large}.

const Ordres = preload("res://simulation/mer_ordres.gd")

static func refus(monde, c):
	return Ordres.refus_mode(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Ordres.mode(monde, c.donnees)
