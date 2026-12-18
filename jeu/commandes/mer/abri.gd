extends RefCounted

# Mettre à l'abri au port ou réarmer : {flotte, abri: bool}.

const Ordres = preload("res://simulation/mer_ordres.gd")

static func refus(monde, c):
	return Ordres.refus_abri(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Ordres.abri(monde, c.donnees)
