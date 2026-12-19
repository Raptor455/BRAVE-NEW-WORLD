extends RefCounted

# Tendre une embuscade (ou la lever) : {armee, oui}. À l'arrêt en terrain couvert.

const Marche = preload("res://simulation/marche.gd")
const Ordres = preload("res://simulation/marche_ordres.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("armee") is String and d.get("oui") is bool):
		return Marche.TEXTES.mal_formee
	return Ordres.refus_embuscade(monde, c.joueur, d.armee, d.oui)

static func executer(monde, c) -> void:
	Ordres.tendre_embuscade(monde, c.donnees.armee, c.donnees.oui)
