extends RefCounted

# « par » propose un traité à « a » : clauses du bloc 171 (durée 6, 12, 24 ou
# 60 mois ; commerce, ports, neutralité ; marchandise et lots, don, subsides,
# prêt ou emprunt). L'ordinateur juge (evaluer) et signe aussitôt s'il accepte ;
# une couronne jouée reçoit une offre de 30 jours.

const C = preload("res://commandes/diplomatie/commun.gd")
const D = preload("res://simulation/diplomatie.gd")
const T = preload("res://simulation/diplomatie_textes.gd")
const Cours = preload("res://simulation/diplomatie_cours.gd")

static func refus(monde, c):
	var r := C.refus(monde, c, "a")
	if r != "":
		return r
	if Cours.clauses(c.donnees.get("clauses")) == null:
		return T.TR_CLAUSES
	return ""

static func executer(monde, c) -> void:
	var e: Dictionary = monde.etat.diplomatie
	e.reponses[c.donnees.par] = Cours.proposer(monde, D, c.donnees.par, c.donnees.a, Cours.clauses(c.donnees.clauses))
