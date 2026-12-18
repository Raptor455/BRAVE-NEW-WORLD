extends RefCounted

# Armer des navires dans un port à chantier : {port, navires {type: nombre}}. Payé comptant.

const Mer = preload("res://simulation/mer.gd")

static func refus(monde, c):
	return Mer.refus_acheter(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Mer.acheter(monde, c.joueur, c.donnees)
