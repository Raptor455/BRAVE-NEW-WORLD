extends RefCounted

# « par » décrète (ou lève, avec « lever ») un embargo contre « contre » : les
# échanges cessent, aucun traité tant qu'il dure, la cour s'en souvient.

const C = preload("res://commandes/diplomatie/commun.gd")
const D = preload("res://simulation/diplomatie.gd")
const T = preload("res://simulation/diplomatie_textes.gd")
const Cours = preload("res://simulation/diplomatie_cours.gd")

static func refus(monde, c):
	var r := C.refus(monde, c, "contre")
	if r != "":
		return r
	var e: Dictionary = monde.etat.diplomatie
	var a: String = c.donnees.par
	var b: String = c.donnees.contre
	if c.donnees.get("lever", false):
		return "" if Cours.embargo(e, a, b) else T.TR_PAS_EMBARGO
	if D.en_guerre(e, a, b) or e.unions.has(D.cle(a, b)) or Cours.traite(e, a, b) != null or Cours.embargo(e, a, b):
		return T.TR_EMBARGO_IMPOSSIBLE
	return ""

static func executer(monde, c) -> void:
	var e: Dictionary = monde.etat.diplomatie
	if c.donnees.get("lever", false):
		Cours.lever_embargo(e, c.donnees.par, c.donnees.contre)
	else:
		Cours.decreter_embargo(e, D, c.donnees.par, c.donnees.contre)
