extends RefCounted

# « par » propose une alliance à « a ». L'ordinateur juge par le regard de sa cour
# (bloc 171) ; une démarche par mois ; refus si les cours se méfient de « par ».

const C = preload("res://commandes/diplomatie/commun.gd")
const D = preload("res://simulation/diplomatie.gd")
const T = preload("res://simulation/diplomatie_textes.gd")

static func refus(monde, c):
	var r := C.refus(monde, c, "a", true)
	if r != "":
		return r
	var rel := D.relation(monde.etat.diplomatie, c.donnees.par, c.donnees.a)
	if rel == "allie":
		return T.DEJA_ALLIES
	if rel == "guerre":
		return T.EN_GUERRE_AVEC
	if D.Cours.neutre(monde.etat.diplomatie, c.donnees.par, c.donnees.a):
		return T.NEUTRALITE
	return ""

static func executer(monde, c) -> void:
	var e: Dictionary = monde.etat.diplomatie
	var a: String = c.donnees.par
	var b: String = c.donnees.a
	C.marquer_delai(e, a, b)
	if D.joue_par_un_joueur(e, b):
		D.Cours.proposer_au_joueur(e, a, b, "allie")
		e.reponses[a] = T.PROPOSITION_ENVOYEE
		return
	var regard := D.Cours.regard(monde, D, b, a)
	if D.accepte_alliance(e, b, a, regard):
		D.allier(e, a, b)
		e.reponses[a] = ""
	else:
		e.reponses[a] = T.ALLIANCE_REFUSEE % [T.le(b), regard.attitude.to_lower()]
