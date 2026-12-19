extends RefCounted

# « par » rejoint la ligue défensive contre « contre » (il faut qu'elle menace :
# 45 au moins), ou la quitte avec « quitter ». Les membres d'une ligue secourent
# celui que la couronne visée attaque.

const C = preload("res://commandes/diplomatie/commun.gd")
const D = preload("res://simulation/diplomatie.gd")
const T = preload("res://simulation/diplomatie_textes.gd")
const Cours = preload("res://simulation/diplomatie_cours.gd")

static func refus(monde, c):
	var r := C.refus(monde, c, "contre")
	if r != "":
		return r
	var e: Dictionary = monde.etat.diplomatie
	if c.donnees.get("quitter", false):
		return "" if Cours.ligue_contre(e, c.donnees.contre).has(c.donnees.par) else T.LG_PAS_MEMBRE
	return ""

static func executer(monde, c) -> void:
	var e: Dictionary = monde.etat.diplomatie
	if c.donnees.get("quitter", false):
		Cours.quitter(e, c.donnees.par, c.donnees.contre)
		e.reponses[c.donnees.par] = ""
	else:
		e.reponses[c.donnees.par] = Cours.rejoindre(monde, D, c.donnees.par, c.donnees.contre)
