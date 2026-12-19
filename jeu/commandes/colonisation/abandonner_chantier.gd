extends RefCounted

# L'armée abandonne le chantier de son fort : {armee}. L'or payé n'est pas rendu.

const Commun = preload("res://commandes/colonisation/commun.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Troupes = preload("res://simulation/troupes.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not d.get("armee") is String:
		return "Commande mal formée"
	var a := Troupes.armee(monde, d.armee)
	if a.is_empty():
		return "Armée inconnue"
	if not Commun.commande(monde, c.joueur, a.camp):
		return "Cette armée n'est pas la vôtre"
	return Colonisation.TEXTES.refus_chantier if Colonisation.chantier(monde, d.armee).is_empty() else ""

static func executer(monde, c) -> void:
	Colonisation.abandonner_chantier(monde, c.donnees.armee)
