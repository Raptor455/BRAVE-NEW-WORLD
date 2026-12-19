extends RefCounted

# Rallier les survivants d'une compagnie dispersée : quelques fidèles se rassemblent
# au lieu de levée, sans renom (bloc 233, cfRally).

const Compagnie = preload("res://simulation/compagnie.gd")

static func refus(monde, c):
	var id := Compagnie.de_joueur(monde, c.joueur)
	if id == "":
		return "Vous n'avez pas de compagnie"
	if not Compagnie.dispersee(monde, id):
		return "La compagnie n'est pas dispersée"
	return ""

static func executer(monde, c) -> void:
	Compagnie.rallier(monde, Compagnie.de_joueur(monde, c.joueur))
