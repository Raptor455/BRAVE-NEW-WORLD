extends RefCounted

# Lever des colons ou des explorateurs dans un port de sa couronne : {lieu, type}
# (bloc 121). Les explorateurs se lèvent seulement dans un port d'Amérique.

const Commun = preload("res://commandes/colonisation/commun.gd")
const Colonisation = preload("res://simulation/colonisation.gd")

static func refus(monde, c):
	var camp := Commun.camp(monde, c.joueur)
	if camp == "":
		return Colonisation.TEXTES.refus_port
	return Colonisation.refus_lever(monde, camp, c.donnees)

static func executer(monde, c) -> void:
	Colonisation.lever(monde, Commun.camp(monde, c.joueur), c.donnees)
