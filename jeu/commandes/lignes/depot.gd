extends RefCounted

# Établir un dépôt de vivres dans un bourg ou une ville à soi : {lieu}. 30 or, 50 rations.

const Lignes = preload("res://simulation/lignes.gd")

static func refus(monde, c):
	return Lignes.refus_depot(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Lignes.creer_depot(monde, c.donnees.lieu)
