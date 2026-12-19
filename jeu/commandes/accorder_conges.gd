extends RefCounted

# Accorder des congés à une armée : {armee}. Dans une ville amie, une fois par mois :
# 20 or, −12 de fatigue, +5 de moral (outils/commandement150.cjs:349-354).

const Troupes = preload("res://simulation/troupes.gd")

static func refus(monde, c):
	return Troupes.refus_conges(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Troupes.accorder_conges(monde, c.donnees.armee)
