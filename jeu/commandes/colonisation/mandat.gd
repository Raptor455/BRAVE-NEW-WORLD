extends RefCounted

# Mandat du gouverneur d'un établissement : {etablissement, mode} ; mode « libre »
# (gestion directe), « secours » (garantir les réserves) ou « export » (vendre les surplus).

const Commun = preload("res://commandes/colonisation/commun.gd")
const Colonisation = preload("res://simulation/colonisation.gd")

static func refus(monde, c):
	var r := Commun.refus_etablissement(monde, c)
	if r != "":
		return r
	if not c.donnees.get("mode") is String:
		return "Commande mal formée"
	return Colonisation.raison_mandat(monde, c.donnees.etablissement, c.donnees.mode)

static func executer(monde, c) -> void:
	Colonisation.donner_mandat(monde, c.donnees.etablissement, c.donnees.mode)
