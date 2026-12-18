extends RefCounted

# Décider du sort de la ville à sa prise : {lieu, sort} (piller ou epargner).

const Sieges = preload("res://simulation/sieges.gd")

static func refus(monde, c):
	var r := Sieges.refus_ordre(monde, c.joueur, c.donnees)
	if r == "" and not c.donnees.get("sort") in Sieges.SORTS:
		return Sieges.TEXTES["sort_inconnu"]
	return r

static func executer(monde, c) -> void:
	Sieges.choisir_sort(monde, c.donnees.lieu, c.donnees.sort)
