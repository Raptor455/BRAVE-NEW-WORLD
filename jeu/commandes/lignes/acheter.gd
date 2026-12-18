extends RefCounted

# Acheter 100 rations pour un dépôt : {lieu}. 10 or.

const Lignes = preload("res://simulation/lignes.gd")

static func refus(monde, c):
	return Lignes.refus_acheter(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Lignes.acheter(monde, c.donnees.lieu)
