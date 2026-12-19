extends RefCounted

# « par » dénonce son traité avec « avec » : un débiteur rembourse aussitôt le
# solde, la cour s'en souvient dix ans ; nouvelle audience après 90 jours.

const C = preload("res://commandes/diplomatie/commun.gd")
const D = preload("res://simulation/diplomatie.gd")
const T = preload("res://simulation/diplomatie_textes.gd")
const Cours = preload("res://simulation/diplomatie_cours.gd")

static func refus(monde, c):
	var r := C.refus(monde, c, "avec")
	if r != "":
		return r
	if Cours.traite(monde.etat.diplomatie, c.donnees.par, c.donnees.avec) == null:
		return T.TR_AUCUN
	return ""

static func executer(monde, c) -> void:
	var e: Dictionary = monde.etat.diplomatie
	e.reponses[c.donnees.par] = Cours.denoncer(monde, D, c.donnees.par, c.donnees.avec)
