extends RefCounted

# Donner l'assaut au repaire de pirates connu tout proche : {flotte, tactique ("" : celle de l'amiral)}.
# Il faut au moins 6 navires de guerre ; des troupes à bord aident à l'abordage.

const Mer = preload("res://simulation/mer.gd")
const Pirates = preload("res://simulation/pirates.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not d.get("flotte") is String:
		return Mer.TEXTES.mal_formee
	var r := Mer.refus_flotte(monde, c.joueur, d.flotte)
	if r != "":
		return r
	return Pirates.refus_assaut(monde, Mer.flotte(monde, d.flotte))

static func executer(monde, c) -> void:
	Pirates.assaut(monde, c.donnees.flotte, String(c.donnees.get("tactique", "")))
