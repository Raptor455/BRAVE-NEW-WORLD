extends RefCounted

# Embarquer une armée sur une flotte au même port : {flotte, armee}.

const Mer = preload("res://simulation/mer.gd")

static func refus(monde, c):
	return Mer.refus_embarquer(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Mer.embarquer(monde, c.donnees)
