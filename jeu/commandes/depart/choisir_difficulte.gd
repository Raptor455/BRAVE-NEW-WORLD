extends RefCounted

# Choisir la difficulté de la partie : {niveau} parmi facile, normal, difficile.
# Réglage commun à toute la partie : seul l'hôte (j1) le choisit, au départ ou
# plus tard par l'écran de départ, comme le menu de la V250.

const Depart = preload("res://simulation/depart.gd")
const HOTE := "j1"

static func refus(_monde, c):
	var n = c.donnees.get("niveau")
	if not n is String or not n in Depart.NIVEAUX:
		return "Difficulté inconnue"
	if c.joueur != HOTE:
		return "Seul l'hôte choisit la difficulté"
	return ""

static func executer(monde, c) -> void:
	Depart.choisir(monde, c.donnees.niveau)
