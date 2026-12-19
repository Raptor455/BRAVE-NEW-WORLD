extends RefCounted

# Des colons fondent une ferme là où ils se tiennent, ou sur le site favorable à 4 km : {armee}.

const Commun = preload("res://commandes/colonisation/commun.gd")
const Colonisation = preload("res://simulation/colonisation.gd")

static func refus(monde, c):
	var r := Commun.refus_armee(monde, c)
	return r if r != "" else Colonisation.raison_fonder_colons(monde, c.donnees.armee)

static func executer(monde, c) -> void:
	Colonisation.fonder_colons(monde, c.donnees.armee)
