extends RefCounted

# Faire sortir la garnison d'une place assiégée contre les assiégeants : {lieu}.

const Sieges = preload("res://simulation/sieges.gd")

static func refus(monde, c):
	return Sieges.refus_sortie(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Sieges.sortie(monde, c.donnees.lieu)
