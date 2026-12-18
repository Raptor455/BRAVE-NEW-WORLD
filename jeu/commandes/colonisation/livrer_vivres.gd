extends RefCounted

# Livrer deux mois de vivres à un établissement : {etablissement} (bloc 160, etRelief).

const Commun = preload("res://commandes/colonisation/commun.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Economie = preload("res://simulation/economie.gd")

static func refus(monde, c):
	var r := Commun.refus_etablissement(monde, c)
	if r != "":
		return r
	var v := Colonisation.etablissement(monde, c.donnees.etablissement)
	if Colonisation.en_guerre(monde, c.donnees.etablissement):
		return "La guerre empêche les convois"
	var b := Colonisation.budget(monde, c.donnees.etablissement)
	if b.stock >= b.plafond:
		return "Le grenier est plein"
	var cout := Colonisation.Regles.cout_vivres(v.pop)
	if Economie.caisse(monde, v.camp) < cout:
		return "Il faut %d or" % cout
	return ""

static func executer(monde, c) -> void:
	Colonisation.livrer_vivres(monde, c.donnees.etablissement)
