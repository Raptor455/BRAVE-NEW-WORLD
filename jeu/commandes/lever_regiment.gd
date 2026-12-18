extends RefCounted

# Lever un régiment dans une ville que l'on tient : {camp, lieu, type}.
# Une levée à la fois par ville ; le régiment paraît au bout du délai de son genre.
# Le prix se paie à la commande, dans la caisse du camp.

const Troupes = preload("res://simulation/troupes.gd")
const Regles = preload("res://simulation/troupes_regles.gd")
const Economie = preload("res://simulation/economie.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("camp") is String and d.get("lieu") is String and d.get("type") is String):
		return "Commande mal formée"
	if not Troupes.commande_par(monde, c.joueur, d.camp):
		return "Ce camp n'est pas le vôtre"
	var t := Regles.type_de(d.type)
	if t.is_empty():
		return "Type de régiment inconnu : %s" % d.type
	if t["garnison"]:
		return "Les compagnies de place ne se lèvent pas ainsi"
	if Troupes.Carte.lieu(d.lieu).is_empty():
		return "Lieu inconnu : %s" % d.lieu
	if Troupes.maitre(monde, d.lieu) != d.camp:
		return "On ne lève des troupes que dans une ville que l'on tient"
	if not Troupes.levee(monde, d.lieu).is_empty():
		return "Une levée est déjà en cours dans cette ville"
	if Economie.caisse(monde, d.camp) < t["prix"]:
		return "Pas assez d'or : %d or" % t["prix"]
	return ""

static func executer(monde, c) -> void:
	Economie.payer(monde, c.donnees.camp, Regles.type_de(c.donnees.type)["prix"])
	Troupes.lancer_levee(monde, c.donnees.camp, c.donnees.lieu, c.donnees.type)
