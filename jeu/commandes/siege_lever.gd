extends RefCounted

# Lever le siège d'une place : {lieu}. Les armées restent sur place sans le rouvrir.

const Sieges = preload("res://simulation/sieges.gd")

static func refus(monde, c):
	return Sieges.refus_ordre(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Sieges.lever(monde, c.donnees.lieu)
