extends RefCounted

# Établir une route maritime entre deux ports : {a, b}.

const Mer = preload("res://simulation/mer.gd")

static func refus(monde, c):
	return Mer.refus_route(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Mer.etablir_route(monde, c.donnees)
