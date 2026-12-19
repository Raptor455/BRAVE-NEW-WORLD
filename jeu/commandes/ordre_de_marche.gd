extends RefCounted

# Ordre de marche : {armee, ordre} ; ordre "" en colonne, « ag » avant-garde,
# « nuit » marche de nuit.

const Marche = preload("res://simulation/marche.gd")
const Ordres = preload("res://simulation/marche_ordres.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("armee") is String and d.get("ordre") is String):
		return Marche.TEXTES.mal_formee
	return Ordres.refus_ordre_de_marche(monde, c.joueur, d.armee, d.ordre)

static func executer(monde, c) -> void:
	Ordres.donner_ordre(monde, c.donnees.armee, c.donnees.ordre)
