extends RefCounted

# Envoyer les éclaireurs : {armee}. Quatre patrouilles, douze jours entre deux sorties.

const Marche = preload("res://simulation/marche.gd")
const Ordres = preload("res://simulation/marche_ordres.gd")

static func refus(monde, c):
	if not c.donnees.get("armee") is String:
		return Marche.TEXTES.mal_formee
	return Ordres.refus_eclaireurs(monde, c.joueur, c.donnees.armee)

static func executer(monde, c) -> void:
	Ordres.envoyer_eclaireurs(monde, c.donnees.armee)
