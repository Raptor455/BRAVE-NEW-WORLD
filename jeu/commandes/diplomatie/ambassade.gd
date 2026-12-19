extends RefCounted

# « par » envoie une ambassade à « a » : 60 or, retour après trois clôtures ;
# la cour s'en souvient (opinion +12, confiance +8). Une guerre l'interrompt.

const C = preload("res://commandes/diplomatie/commun.gd")
const D = preload("res://simulation/diplomatie.gd")
const T = preload("res://simulation/diplomatie_textes.gd")
const Cours = preload("res://simulation/diplomatie_cours.gd")

static func refus(monde, c):
	var r := C.refus(monde, c, "a")
	if r != "":
		return r
	var e: Dictionary = monde.etat.diplomatie
	if D.en_guerre(e, c.donnees.par, c.donnees.a):
		return T.AM_GUERRE
	if Cours.co(e).ambassades.has(c.donnees.par + ">" + c.donnees.a):
		return T.AM_EN_COURS
	if Cours.or_de(monde, c.donnees.par) < Cours.AMBASSADE_COUT:
		return T.AM_OR
	return ""

static func executer(monde, c) -> void:
	var e: Dictionary = monde.etat.diplomatie
	e.reponses[c.donnees.par] = Cours.ambassade(monde, D, c.donnees.par, c.donnees.a)
