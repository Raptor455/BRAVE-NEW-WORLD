extends RefCounted

# Ravitailler une armée d'office depuis un dépôt : {lieu, armee} ; armee "" pour arrêter.

const Lignes = preload("res://simulation/lignes.gd")

static func refus(monde, c):
	if not c.donnees.get("armee") is String:
		return Lignes.TEXTES["mal_formee"]
	return Lignes.refus_ordre_depot(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Lignes.ravitailler_d_office(monde, c.donnees.lieu, c.donnees.armee)
