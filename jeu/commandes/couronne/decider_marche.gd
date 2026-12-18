extends RefCounted

# Décider des marchés d'une couronne : {puissance, ordre}, ordre parmi
# {action: "edit", valeur: libre|reserve|foire}, {action: "priorite", id}
# (un second ordre sur la même ville la retire) et {action: "batir", id, g}
# (0 moulins, 1 scierie, 2 tissages, payé sur le trésor). Le refus est celui de la
# règle (couronne_marches.decider) ; un refus ne change rien.

const Couronne = preload("res://simulation/couronne.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("puissance") is String and d.get("ordre") is Dictionary):
		return "Commande mal formée"
	if not Couronne.commande_par(monde, c.joueur, d.puissance):
		return "Cette couronne n'est pas la vôtre"
	return Couronne.refus_marche(monde, d.puissance, d.ordre)

static func executer(monde, c) -> void:
	Couronne.decider_marche(monde, c.donnees.puissance, c.donnees.ordre)
