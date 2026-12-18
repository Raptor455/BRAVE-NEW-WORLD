extends RefCounted

# Rompre le contrat en cours : prime rendue, renom −2, fidélité des officiers −12.

const Compagnie = preload("res://simulation/compagnie.gd")

static func refus(monde, c):
	var id := Compagnie.de_joueur(monde, c.joueur)
	if id == "":
		return "Vous n'avez pas de compagnie"
	if Compagnie.fiche(monde, id).contrat.is_empty():
		return "Aucun contrat en cours"
	return ""

static func executer(monde, c) -> void:
	Compagnie.rompre(monde, Compagnie.de_joueur(monde, c.joueur))
