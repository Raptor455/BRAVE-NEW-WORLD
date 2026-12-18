extends RefCounted

# Mettre à terre les troupes d'une flotte, au port ou sur la plage la plus proche : {flotte}.

const Mer = preload("res://simulation/mer.gd")

static func refus(monde, c):
	return Mer.refus_debarquer(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Mer.debarquer(monde, c.donnees)
