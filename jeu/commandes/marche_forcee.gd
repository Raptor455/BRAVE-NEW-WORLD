extends RefCounted

# Marche forcée ou allure normale : {armee, oui}. +25 % de vitesse, fatigue +9 par jour au lieu de +4.

const Marche = preload("res://simulation/marche.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("armee") is String and d.get("oui") is bool):
		return Marche.TEXTES.mal_formee
	return Marche.refus_ordre(monde, c.joueur, d.armee)

static func executer(monde, c) -> void:
	Marche.marche_forcee(monde, c.donnees.armee, c.donnees.oui)
