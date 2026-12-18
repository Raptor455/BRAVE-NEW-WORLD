extends RefCounted

# Élever une palissade payée par le trésor, au village même : {etablissement} (bloc 160).

const Commun = preload("res://commandes/colonisation/commun.gd")
const Colonisation = preload("res://simulation/colonisation.gd")

static func refus(monde, c):
	var r := Commun.refus_etablissement(monde, c)
	if r != "":
		return r
	return Colonisation.raison_palissade(monde, c.donnees.etablissement)

static func executer(monde, c) -> void:
	Colonisation.palissade(monde, c.donnees.etablissement)
