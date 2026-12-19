extends RefCounted

# Mission de la flotte : {flotte, mission: patrouille | course | blocus | vide, port (blocus)}.

const Ordres = preload("res://simulation/mer_ordres.gd")

static func refus(monde, c):
	return Ordres.refus_mission(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Ordres.mission(monde, c.donnees)
