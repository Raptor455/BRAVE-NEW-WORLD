extends RefCounted

# Garnison et patrouilles d'une armée : {armee, acte}. Actes (simulation/garnison.gd) :
# entrer, sortir (de la garnison de la ville où elle se tient), patrouille (en lever
# une, 3 or puis 3 or par mois), rappeler (une patrouille de cette ville).

const Garnison = preload("res://simulation/garnison.gd")

static func refus(monde, c):
	return Garnison.refus(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Garnison.executer(monde, c.donnees)
