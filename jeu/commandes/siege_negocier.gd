extends RefCounted

# Proposer la reddition à la garnison : {lieu}. Une proposition tous les dix jours.

const Sieges = preload("res://simulation/sieges.gd")

static func refus(monde, c):
	return Sieges.refus_negocier(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Sieges.negocier(monde, c.donnees.lieu)
