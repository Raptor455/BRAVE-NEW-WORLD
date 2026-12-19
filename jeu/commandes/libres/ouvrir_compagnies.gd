extends RefCounted

# Ouvrir le marché des compagnies libres : les vingt bandes de 1607 entrent en campagne.

const Libres = preload("res://simulation/libres.gd")

static func refus(monde, c):
	if c.joueur == "" or c.joueur.begins_with("ia"):
		return "L'ordinateur n'ouvre pas le marché"
	if Libres.ouvert(monde):
		return "Le marché est déjà ouvert"
	return ""

static func executer(monde, c) -> void:
	Libres.ouvrir(monde)
