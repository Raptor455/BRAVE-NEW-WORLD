extends RefCounted

# Secours à une province de son pays éprouvée par la guerre : {pays, province}.
# 15 or : +12 de stabilité, +4 de population, et trente jours de soutien.

const Controle = preload("res://simulation/controle.gd")

static func refus(monde, c):
	return Controle.refus_secours(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Controle.secourir(monde, c.donnees)
