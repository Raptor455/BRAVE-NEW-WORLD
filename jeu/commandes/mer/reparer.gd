extends RefCounted

# Réparer une flotte usée, au mouillage d'un port à soi : {flotte}. Coût : 1 or par navire
# et par tranche de 10 points d'usure.

const Mer = preload("res://simulation/mer.gd")

static func refus(monde, c):
	return Mer.refus_reparer(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Mer.reparer(monde, c.donnees)
