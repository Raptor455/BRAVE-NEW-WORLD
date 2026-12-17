extends RefCounted

# « par » rompt son alliance avec « avec ».

const C = preload("res://commandes/diplomatie/commun.gd")
const D = preload("res://simulation/diplomatie.gd")
const T = preload("res://simulation/diplomatie_textes.gd")

static func refus(monde, c):
	var r := C.refus(monde, c, "avec")
	if r != "":
		return r
	if monde.etat.diplomatie.unions.has(D.cle(c.donnees.par, c.donnees.avec)):
		return T.MEME_ROI_RUPTURE
	if D.relation(monde.etat.diplomatie, c.donnees.par, c.donnees.avec) != "allie":
		return T.PAS_ALLIES
	return ""

static func executer(monde, c) -> void:
	D.rompre(monde.etat.diplomatie, c.donnees.par, c.donnees.avec)
