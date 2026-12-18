extends RefCounted

# Lancer un chantier au camp : {batiment}, payé d'avance, un seul à la fois.

const Camp = preload("res://simulation/camp.gd")
const Compagnie = preload("res://simulation/compagnie.gd")

static func refus(monde, c):
	var id := Compagnie.de_joueur(monde, c.joueur)
	if id == "" or Camp.maison(monde, id).get("camp", {}).is_empty():
		return "Vous n'avez pas de camp"
	var b = c.donnees.get("batiment")
	if not b is String:
		return Camp.TEXTES.inconnu
	return Camp.refus_construction(Camp.maison(monde, id).camp, b, Camp.Economie.caisse(monde, id))

static func executer(monde, c) -> void:
	Camp.construire(monde, Compagnie.de_joueur(monde, c.joueur), c.donnees.batiment)
