extends RefCounted

# Des explorateurs partent seuls vers l'inconnu, ou s'arrêtent : {armee, oui}.

const Commun = preload("res://commandes/colonisation/commun.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Troupes = preload("res://simulation/troupes.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not d.get("armee") is String or not d.get("oui") is bool:
		return "Commande mal formée"
	var a := Troupes.armee(monde, d.armee)
	if a.is_empty():
		return "Armée inconnue"
	if not Commun.commande(monde, c.joueur, a.camp):
		return "Cette armée n'est pas la vôtre"
	return Colonisation.refus_explorer(monde, d.armee)

static func executer(monde, c) -> void:
	Colonisation.explorer(monde, c.donnees.armee, c.donnees.oui)
