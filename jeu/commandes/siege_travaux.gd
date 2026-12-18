extends RefCounted

# Lancer un chantier devant une place : {lieu, chantier} (contrevallation,
# circonvallation, echelles, gabions, approches, batteries, mine).

const Sieges = preload("res://simulation/sieges.gd")

static func refus(monde, c):
	return Sieges.refus_travaux(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Sieges.lancer_travaux(monde, c.donnees.lieu, c.donnees.chantier)
