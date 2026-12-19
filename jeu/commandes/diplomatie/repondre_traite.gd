extends RefCounted

# « par » accepte ou refuse l'offre de traité « id » qu'il a reçue, ou retire la
# sienne (« action » : accepter, refuser, retirer). Bloc 171.

const C = preload("res://commandes/diplomatie/commun.gd")
const D = preload("res://simulation/diplomatie.gd")
const T = preload("res://simulation/diplomatie_textes.gd")
const Cours = preload("res://simulation/diplomatie_cours.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("par") is String and C._entier(d.get("id")) and d.get("action") in ["accepter", "refuser", "retirer"]):
		return T.MAL_FORMEE
	if monde.etat.diplomatie.maitres.get(d.par, D.IA) != c.joueur:
		return T.PAS_VOTRE_COURONNE
	return ""

static func executer(monde, c) -> void:
	var e: Dictionary = monde.etat.diplomatie
	e.reponses[c.donnees.par] = Cours.repondre(monde, D, c.donnees.par, int(c.donnees.id), c.donnees.action)
