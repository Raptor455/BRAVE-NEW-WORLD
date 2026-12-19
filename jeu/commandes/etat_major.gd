extends RefCounted

# Organiser l'état-major d'une armée : {armee, acte, corps?, regiment?, general?, mode?, vers?}.
# Actes (simulation/etat_major.gd) : second (general libre ici, ou "" pour en
# recruter un, 70 or), liberer, corps, repartir (eq, armes, chef), garde
# (regiment, ou -1 pour le meilleur), detacher, promouvoir, promettre, rejoindre,
# ceder (un régiment à l'armée vers), reunir (l'armée vers devient un corps).

const Troupes = preload("res://simulation/troupes.gd")
const EtatMajor = preload("res://simulation/etat_major.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("armee") is String and d.get("acte") is String):
		return "Commande mal formée"
	for cle in ["corps", "regiment"]:
		if d.has(cle) and not (d[cle] is int or d[cle] is float):
			return "Commande mal formée"
	for cle in ["general", "mode", "vers"]:
		if d.has(cle) and not d[cle] is String:
			return "Commande mal formée"
	var a := Troupes.armee(monde, d.armee)
	if a.is_empty():
		return "Armée inconnue"
	if not Troupes.commande_par(monde, c.joueur, a.camp):
		return "Cette armée n'est pas la vôtre"
	return EtatMajor.refus(monde, d.armee, d)

static func executer(monde, c) -> void:
	EtatMajor.executer(monde, c.donnees.armee, c.donnees)
