extends RefCounted

# Fixer l'impôt d'une puissance : {camp, impot} avec impot « bas », « norm » ou « haut ».
# L'impôt change le revenu des villes et la cible de leur ordre public dès la clôture suivante.

const Economie = preload("res://simulation/economie.gd")
const Troupes = preload("res://simulation/troupes.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("camp") is String and d.get("impot") is String):
		return "Commande mal formée"
	if not Economie.puissance(d.camp):
		return "Seule une puissance lève l'impôt"
	if not Troupes.commande_par(monde, c.joueur, d.camp):
		return "Ce camp n'est pas le vôtre"
	if not Economie.IMPOTS.has(d.impot):
		return "Impôt inconnu : %s" % d.impot
	return ""

static func executer(monde, c) -> void:
	Economie.fixer_impot(monde, c.donnees.camp, c.donnees.impot)
