extends RefCounted

# Déménager le camp là où la compagnie fait halte : 40 or, palissade et grenier
# laissés, chantier perdu, sept jours sans effet.

const Camp = preload("res://simulation/camp.gd")
const Compagnie = preload("res://simulation/compagnie.gd")

static func refus(monde, c):
	var id := Compagnie.de_joueur(monde, c.joueur)
	if id == "" or Camp.maison(monde, id).get("camp", {}).is_empty():
		return "Vous n'avez pas de camp"
	var ici := Compagnie.ici(monde, id)
	if ici == "":
		return "Faites halte pour déménager le camp"
	if ici == Camp.maison(monde, id).camp.lieu:
		return "Le camp est déjà ici"
	return Camp.refus_demenagement(Camp.maison(monde, id).camp, Camp.contexte(monde, id, ici))

static func executer(monde, c) -> void:
	var id := Compagnie.de_joueur(monde, c.joueur)
	Camp.deplacer(monde, id, Compagnie.ici(monde, id))
