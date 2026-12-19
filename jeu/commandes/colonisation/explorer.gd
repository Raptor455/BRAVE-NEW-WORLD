extends RefCounted

# Des explorateurs partent seuls vers l'inconnu, ou s'arrêtent : {armee, oui}.

const Commun = preload("res://commandes/colonisation/commun.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Troupes = preload("res://simulation/troupes.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not d.get("oui") is bool:
		return Colonisation.TEXTES.mal_formee
	if d.oui:   # partir : arrêtés, à terre, en Amérique, comme tout ordre d'armée
		var r := Commun.refus_armee(monde, c)
		if r != "":
			return r
	elif not d.get("armee") is String or Troupes.armee(monde, d.armee).is_empty():
		return "Armée inconnue"
	elif not Commun.commande(monde, c.joueur, Troupes.armee(monde, d.armee).camp):
		return "Cette armée n'est pas la vôtre"
	return Colonisation.refus_explorer(monde, d.armee)

static func executer(monde, c) -> void:
	Colonisation.explorer(monde, c.donnees.armee, c.donnees.oui)
