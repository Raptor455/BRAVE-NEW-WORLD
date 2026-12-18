extends RefCounted

# Faire un exemple dans une armée mutinée : {armee}. −10 % d'hommes, +15 de moral,
# fin de la mutinerie. (La prime aux mutins attend la caisse de l'économie.)

const Troupes = preload("res://simulation/troupes.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not d.get("armee") is String:
		return "Commande mal formée"
	var a := Troupes.armee(monde, d.armee)
	if a.is_empty():
		return "Armée inconnue"
	if not Troupes.commande_par(monde, c.joueur, a.camp):
		return "Cette armée n'est pas la vôtre"
	if not a.mutinee:
		return "Cette armée n'est pas mutinée"
	return ""

static func executer(monde, c) -> void:
	Troupes.faire_un_exemple(monde, c.donnees.armee)
