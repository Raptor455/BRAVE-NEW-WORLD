extends RefCounted

# Suivre une escadre : {flotte, guide} ; guide vide rompt le suivi.

const Ordres = preload("res://simulation/mer_ordres.gd")

static func refus(monde, c):
	return Ordres.refus_suivre(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Ordres.suivre(monde, c.donnees)
