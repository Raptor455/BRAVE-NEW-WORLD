extends RefCounted

# « par » propose la paix à « contre » : indemnité « or » (> 0 : par verse, par
# centaines, de −1 000 à 1 000) et sort des villes en jeu « villes » {ville: couronne
# qui la reçoit}. L'ordinateur juge les termes (juge_paix) avec les forces et les
# villes réelles ; une couronne jouée reçoit une proposition (30 jours pour répondre).
# Une démarche par mois. L'indemnité est versée dans la limite de la caisse.

const C = preload("res://commandes/diplomatie/commun.gd")
const D = preload("res://simulation/diplomatie.gd")
const T = preload("res://simulation/diplomatie_textes.gd")
const Cours = preload("res://simulation/diplomatie_cours.gd")

static func refus(monde, c):
	var r := C.refus(monde, c, "contre", true)
	if r != "":
		return r
	var gold = c.donnees.get("or", 0)
	if not (gold is int or (gold is float and gold == floorf(gold))) or absf(gold) > D.INDEMNITE_MAX:
		return T.INDEMNITE_INVALIDE
	if not D.en_guerre(monde.etat.diplomatie, c.donnees.par, c.donnees.contre):
		return T.PAS_EN_GUERRE
	var villes = c.donnees.get("villes", {})
	if not villes is Dictionary:
		return T.MAL_FORMEE
	var en_jeu := D.villes_en_jeu(monde, c.donnees.par, c.donnees.contre).map(func(v): return v.id)
	for id in villes:
		if not en_jeu.has(id) or not villes[id] in [c.donnees.par, c.donnees.contre]:
			return T.VILLES_INVALIDES
	return ""

static func termes(c) -> Dictionary:
	return {"c": c.donnees.get("villes", {}).duplicate(), "or": int(c.donnees.get("or", 0))}

static func executer(monde, c) -> void:
	var e: Dictionary = monde.etat.diplomatie
	var a: String = c.donnees.par
	var b: String = c.donnees.contre
	var t := termes(c)
	if t.or > 0:
		t.or = mini(t.or, floori(Cours.or_de(monde, a)))
	C.marquer_delai(e, a, b)
	if D.joue_par_un_joueur(e, b):
		Cours.proposer_au_joueur(e, a, b, "paix", "", false, t)
		e.reponses[a] = T.PROPOSITION_ENVOYEE
		return
	var j := D.juge_paix(b, a, D.contexte_paix(monde, b, a, t))
	var raisons: Array = j.raisons.filter(func(x): return x[1] < -3)
	raisons.sort_custom(func(x, y): return x[1] < y[1])
	e.reponses[a] = "" if j.accepte else ", ".join(raisons.slice(0, 2).map(func(x): return x[0]))
	if j.accepte:
		D.signer_paix(monde, a, b, t)
