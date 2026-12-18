extends RefCounted

# Prendre ou laisser le train de bagages : {armee, avec (booléen)}.
# Avec bagages, l'armée porte 35 jours de vivres au lieu de 20.

const Troupes = preload("res://simulation/troupes.gd")
const Ravitaillement = preload("res://simulation/ravitaillement.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not d.get("armee") is String or not d.get("avec") is bool:
		return "Commande mal formée"
	var a := Troupes.armee(monde, d.armee)
	if a.is_empty():
		return "Armée inconnue"
	if not Troupes.commande_par(monde, c.joueur, a.camp):
		return "Cette armée n'est pas la vôtre"
	if Ravitaillement.bagages(monde, d.armee) == d.avec:
		return Ravitaillement.TEXTES["deja_bagages" if d.avec else "deja_sans_bagages"]
	return ""

static func executer(monde, c) -> void:
	Ravitaillement.changer_bagages(monde, c.donnees.armee, c.donnees.avec)
