extends RefCounted

# Lever des volontaires dans la ville où la compagnie fait halte : 1 or par homme,
# 12 à la fois (18 avec un lieutenant), jusqu'à l'effectif d'une compagnie franche.

const Compagnie = preload("res://simulation/compagnie.gd")
const Marche = preload("res://simulation/marche.gd")

static func refus(monde, c):
	var id := Compagnie.de_joueur(monde, c.joueur)
	if id == "":
		return "Vous n'avez pas de compagnie"
	var f := Compagnie.fiche(monde, id)
	if Marche.lieu(monde, f.armee) == "":
		return "Faites halte dans une ville pour recruter"
	if Compagnie.recrues_possibles(monde, id) == 0:
		return "La compagnie est au complet"
	if f.or < 1:
		return "La caisse est vide"
	return ""

static func executer(monde, c) -> void:
	Compagnie.recruter(monde, Compagnie.de_joueur(monde, c.joueur))
