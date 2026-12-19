extends RefCounted

# Acte sur une ville d'Amérique de sa couronne : {lieu, acte} ; acte « direct »,
# « assemblee », « compagnie » (institution), « foire » (foire franche) ou « amnistie ».

const Commun = preload("res://commandes/colonisation/commun.gd")
const Possessions = preload("res://simulation/possessions.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not d.get("lieu") is String or not d.get("acte") is String:
		return "Commande mal formée"
	return Possessions.refus_acte(monde, Commun.camp(monde, c.joueur), d.lieu, d.acte)

static func executer(monde, c) -> void:
	Possessions.acte(monde, Commun.camp(monde, c.joueur), c.donnees.lieu, c.donnees.acte)
