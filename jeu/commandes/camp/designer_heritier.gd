extends RefCounted

# Désigner l'héritier de la maison : {membre}, un parent par le sang, majeur.

const Camp = preload("res://simulation/camp.gd")
const Compagnie = preload("res://simulation/compagnie.gd")

static func refus(monde, c):
	var id := Compagnie.de_joueur(monde, c.joueur)
	if id == "" or Camp.maison(monde, id).is_empty():
		return "Vous n'avez pas de compagnie"
	var m = c.donnees.get("membre")
	if not m is String:
		return Camp.TEXTES.inconnu_membre
	return Camp.refus_designation(monde, id, m)

static func executer(monde, c) -> void:
	Camp.designer(monde, Compagnie.de_joueur(monde, c.joueur), c.donnees.membre)
