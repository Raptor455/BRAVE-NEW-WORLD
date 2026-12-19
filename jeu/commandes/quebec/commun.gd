extends RefCounted

# Refus commun aux gestes du guide : partie guidée en cours, joueur maître de la France.

const Quebec = preload("res://simulation/quebec.gd")
const Couronne = preload("res://simulation/couronne.gd")

static func refus(monde, c, etape: int) -> String:
	if not Quebec.actif(monde) or int(Quebec.etat(monde).fin) > 0:
		return Quebec.TEXTES.refus_guide
	if Couronne.puissance_du_joueur(monde, c.joueur) != Quebec.CAMP:
		return Quebec.TEXTES.refus_guide
	if etape >= 0 and int(Quebec.etat(monde).etape) != etape:
		return Quebec.TEXTES.refus_etape
	return ""
