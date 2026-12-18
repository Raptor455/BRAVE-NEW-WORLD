extends RefCounted

# Verser une prime aux mutins : {armee}. max(20, 4 par régiment) or pris dans la
# caisse du camp, +20 de moral, fin de la mutinerie.

const Troupes = preload("res://simulation/troupes.gd")
const Economie = preload("res://simulation/economie.gd")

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
	if Economie.caisse(monde, a.camp) < Troupes.cout_prime(monde, d.armee):
		return "Pas assez d'or : %d or" % Troupes.cout_prime(monde, d.armee)
	return ""

static func executer(monde, c) -> void:
	var a := Troupes.armee(monde, c.donnees.armee)
	Economie.payer(monde, a.camp, Troupes.cout_prime(monde, c.donnees.armee))
	Troupes.verser_prime(monde, c.donnees.armee)
