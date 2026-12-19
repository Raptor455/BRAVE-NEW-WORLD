extends RefCounted

# Ordre sur une place secondaire que l'on tient : {pays, lieu, action}.
# action : « ameliorer » (40 or vers le niveau II, 70 vers le III), « renforcer »
# (réserve de 100 hommes pour 10 or, trois par pays) ou « retirer » (sans remboursement).

const Controle = preload("res://simulation/controle.gd")

static func refus(monde, c):
	return Controle.ordre_de_place(monde, c.joueur, c.donnees).refus

static func executer(monde, c) -> void:
	Controle.ordre_de_place(monde, c.joueur, c.donnees, true)
