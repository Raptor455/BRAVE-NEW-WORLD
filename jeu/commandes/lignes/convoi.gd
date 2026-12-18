extends RefCounted

# Envoyer un convoi d'un dépôt vers une armée : {lieu, armee}. Il est jugé à son arrivée.

const Lignes = preload("res://simulation/lignes.gd")

static func refus(monde, c):
	return Lignes.refus_convoi(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Lignes.envoyer(monde, c.donnees.lieu, c.donnees.armee)
