extends RefCounted

# Des colons s'installent dans un village de leur camp à moins de 3 km : {armee}.

const Commun = preload("res://commandes/colonisation/commun.gd")
const Colonisation = preload("res://simulation/colonisation.gd")

static func refus(monde, c):
	var r := Commun.refus_armee(monde, c)
	if r != "":
		return r
	return Colonisation.TEXTES.refus_village if Colonisation.village_a_rejoindre(monde, c.donnees.armee) == "" else ""

static func executer(monde, c) -> void:
	Colonisation.rejoindre(monde, c.donnees.armee)
