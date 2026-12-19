extends RefCounted

# Faire halte : {flotte}.

const Ordres = preload("res://simulation/mer_ordres.gd")

static func refus(monde, c):
	return Ordres.refus_halte(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Ordres.halte(monde, c.donnees)
