extends RefCounted

# Réunir deux escadres au même mouillage : {flotte, avec}.

const Ordres = preload("res://simulation/mer_ordres.gd")

static func refus(monde, c):
	return Ordres.refus_reunir(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Ordres.reunir(monde, c.donnees)
