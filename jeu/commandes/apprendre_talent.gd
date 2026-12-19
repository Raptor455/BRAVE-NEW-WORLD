extends RefCounted

# Placer un point de talent du capitaine : {talent: « gestion », « cour » ou « mer »}.
# Gestion : −1 or de solde par semaine par rang ; cour : +2 or aux primes par rang.

const Compagnie = preload("res://simulation/compagnie.gd")

static func refus(monde, c):
	if not c.donnees.get("talent") is String:
		return "Commande mal formée"
	var id := Compagnie.de_joueur(monde, c.joueur)
	if id == "":
		return "Vous n'avez pas de compagnie"
	return Compagnie.refus_talent(monde, id, c.donnees.talent)

static func executer(monde, c) -> void:
	Compagnie.apprendre_talent(monde, Compagnie.de_joueur(monde, c.joueur), c.donnees.talent)
