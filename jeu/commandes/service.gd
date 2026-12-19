extends RefCounted

# Service d'une armée et de ses régiments : {armee, acte, regiment?, valeur?}.
# Actes (simulation/service.gd) : exercer, citer, prioriser (regiment) ;
# mobiliser (100 hommes de réserve, 25 or), deleguer (renforts), premiere ;
# mission (valeur : veille, repos, initiative, direct) ; conges ;
# doctrine (valeur : pays, elan, ligne, libre) ;
# nommer (regiment, valeur : tradition ou origine).

const Troupes = preload("res://simulation/troupes.gd")
const Service = preload("res://simulation/service.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("armee") is String and d.get("acte") is String):
		return "Commande mal formée"
	if d.has("regiment") and not (d.regiment is int or d.regiment is float):
		return "Commande mal formée"
	if d.has("valeur") and not d.valeur is String:
		return "Commande mal formée"
	var a := Troupes.armee(monde, d.armee)
	if a.is_empty():
		return "Armée inconnue"
	if not Troupes.commande_par(monde, c.joueur, a.camp):
		return "Cette armée n'est pas la vôtre"
	return Service.refus(monde, d.armee, d)

static func executer(monde, c) -> void:
	Service.executer(monde, c.donnees.armee, c.donnees)
