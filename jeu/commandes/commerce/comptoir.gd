extends RefCounted

# Ouvrir un comptoir dans un lieu d'Amérique qu'on tient : {lieu}. 80 or.

const Commerce = preload("res://simulation/commerce.gd")

static func refus(monde, c):
	return Commerce.refus_comptoir(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Commerce.ouvrir_comptoir(monde, c.joueur, String(c.donnees.lieu))
