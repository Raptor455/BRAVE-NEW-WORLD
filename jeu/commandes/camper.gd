extends RefCounted

# Établir un camp fortifié là où l'armée s'est arrêtée, en rase campagne : {armee}.
# Un jour de travaux, puis repos de 15 par jour jusqu'au départ.

const Marche = preload("res://simulation/marche.gd")
const Ordres = preload("res://simulation/marche_ordres.gd")

static func refus(monde, c):
	if not c.donnees.get("armee") is String:
		return Marche.TEXTES.mal_formee
	return Ordres.refus_camper(monde, c.joueur, c.donnees.armee)

static func executer(monde, c) -> void:
	Ordres.camper(monde, c.donnees.armee)
