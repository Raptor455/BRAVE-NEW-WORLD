extends RefCounted

# Mettre une armée en marche vers un lieu : {armee, vers}. Le chemin est le plus
# court par terre ; il est refusé si la neige le ferme déjà, ou si l'armée se bat.

const Marche = preload("res://simulation/marche.gd")
const Bataille = preload("res://simulation/bataille.gd")
const TextesBataille = preload("res://simulation/bataille_textes.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("armee") is String and d.get("vers") is String):
		return Marche.TEXTES.mal_formee
	var r = Marche.refus_marcher(monde, c.joueur, d.armee, d.vers)
	if r == "" and Bataille.engagee(monde, d.armee):
		return TextesBataille.ENGAGEE
	return r

static func executer(monde, c) -> void:
	Marche.marcher(monde, c.donnees.armee, c.donnees.vers)
