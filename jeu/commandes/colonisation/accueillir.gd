extends RefCounted

# Accueillir 40 habitants pour 80 or : {etablissement} (bloc 160, etInvite).

const Commun = preload("res://commandes/colonisation/commun.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Economie = preload("res://simulation/economie.gd")

static func refus(monde, c):
	var r := Commun.refus_etablissement(monde, c)
	if r != "":
		return r
	var v := Colonisation.etablissement(monde, c.donnees.etablissement)
	if not Colonisation.Regles.peut_accueillir(v, Colonisation.en_guerre(monde, c.donnees.etablissement), Economie.caisse(monde, v.camp)):
		return "Impossible en temps de disette, près de devenir ville, ou sans %d or" % Colonisation.Regles.ACCUEIL.or
	return ""

static func executer(monde, c) -> void:
	Colonisation.accueillir(monde, c.donnees.etablissement)
