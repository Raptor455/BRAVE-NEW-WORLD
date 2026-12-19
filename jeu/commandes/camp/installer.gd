extends RefCounted

# Installer le camp de base là où la compagnie fait halte, hors des villes : 40 or.

const Camp = preload("res://simulation/camp.gd")
const Compagnie = preload("res://simulation/compagnie.gd")

static func refus(monde, c):
	var id := Compagnie.de_joueur(monde, c.joueur)
	if id == "" or Camp.maison(monde, id).is_empty():
		return "Vous n'avez pas de compagnie"
	var ici := Compagnie.ici(monde, id)
	if ici == "":
		return "Faites halte pour installer le camp"
	return Camp.refus_installation(Camp.contexte(monde, id, ici))

static func executer(monde, c) -> void:
	var id := Compagnie.de_joueur(monde, c.joueur)
	Camp.installer(monde, id, Compagnie.ici(monde, id))
