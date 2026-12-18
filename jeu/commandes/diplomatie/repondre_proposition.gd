extends RefCounted

# « par » répond (« oui » vrai ou faux) à la proposition « id » d'une autre
# couronne : paix, alliance, ou appel d'un allié attaqué (refuser coûte 5 de
# réputation et rompt l'alliance). Blocs 021 et 166.

const C = preload("res://commandes/diplomatie/commun.gd")
const D = preload("res://simulation/diplomatie.gd")
const T = preload("res://simulation/diplomatie_textes.gd")
const Cours = preload("res://simulation/diplomatie_cours.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("par") is String and C._entier(d.get("id")) and d.get("oui") is bool):
		return T.MAL_FORMEE
	var e: Dictionary = monde.etat.diplomatie
	if e.maitres.get(d.par, D.IA) != c.joueur:
		return T.PAS_VOTRE_COURONNE
	if not Cours.propositions_pour(e, d.par).any(func(p): return int(p.id) == int(d.id)):
		return T.TR_OFFRE_ABSENTE
	return ""

static func executer(monde, c) -> void:
	var e: Dictionary = monde.etat.diplomatie
	e.reponses[c.donnees.par] = Cours.repondre_proposition(monde, D, c.donnees.par, int(c.donnees.id), c.donnees.oui)
