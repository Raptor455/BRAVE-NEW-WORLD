extends RefCounted

# Donner l'assaut à une place assiégée : {lieu}.

const Sieges = preload("res://simulation/sieges.gd")

static func refus(monde, c):
	return Sieges.refus_ordre(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Sieges.assaut(monde, c.donnees.lieu)
