extends RefCounted

# Mission « Surveiller les environs » (ou la révoquer) : {armee, oui}.
# Les éclaireurs repartent dès qu'ils sont prêts.

const Marche = preload("res://simulation/marche.gd")
const Ordres = preload("res://simulation/marche_ordres.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("armee") is String and d.get("oui") is bool):
		return Marche.TEXTES.mal_formee
	return Marche.refus_ordre(monde, c.joueur, d.armee)

static func executer(monde, c) -> void:
	Ordres.surveiller(monde, c.donnees.armee, c.donnees.oui)
