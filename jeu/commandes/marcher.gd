extends RefCounted

# Mettre une armée en marche vers un lieu : {armee, vers}. Le chemin est le plus
# court par terre ; il est refusé si la neige le ferme déjà.

const Marche = preload("res://simulation/marche.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("armee") is String and d.get("vers") is String):
		return Marche.TEXTES.mal_formee
	return Marche.refus_marcher(monde, c.joueur, d.armee, d.vers)

static func executer(monde, c) -> void:
	Marche.marcher(monde, c.donnees.armee, c.donnees.vers)
