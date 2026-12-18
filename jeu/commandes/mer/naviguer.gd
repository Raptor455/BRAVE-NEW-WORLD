extends RefCounted

# Mettre une flotte en route : {flotte, port} ou {flotte, x, y} (point en mer), mode « large » ou « cote » facultatif.

const Mer = preload("res://simulation/mer.gd")

static func refus(monde, c):
	return Mer.refus_naviguer(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Mer.naviguer(monde, c.donnees)
