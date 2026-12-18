extends RefCounted

# Choisir la difficulté de la partie : {niveau} parmi facile, normal, difficile.
# Seul un joueur la choisit, au départ ou plus tard par l'écran de départ.

const Depart = preload("res://simulation/depart.gd")

static func refus(_monde, c):
	var n = c.donnees.get("niveau")
	if not n is String or not n in Depart.NIVEAUX:
		return "Difficulté inconnue"
	if c.joueur == "" or c.joueur.begins_with("ia"):
		return "L'ordinateur ne choisit pas la difficulté"
	return ""

static func executer(monde, c) -> void:
	Depart.choisir(monde, c.donnees.niveau)
