extends RefCounted

# Arrêter une armée là où elle est : {armee}.

const Marche = preload("res://simulation/marche.gd")

static func refus(monde, c):
	if not c.donnees.get("armee") is String:
		return Marche.TEXTES.mal_formee
	return Marche.refus_ordre(monde, c.joueur, c.donnees.armee)

static func executer(monde, c) -> void:
	monde.DOMAINES["ia"].Missions.ordre_manuel(monde, c.donnees.armee)
	Marche.halte(monde, c.donnees.armee)
