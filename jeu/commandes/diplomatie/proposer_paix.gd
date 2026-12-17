extends RefCounted

# « par » propose la paix à « contre », avec une indemnité « or » (> 0 : par verse).
# L'ordinateur juge les termes (règle juge_paix) ; une démarche par mois.
# Les forces, les villes et le versement de l'or (borné par le trésor) seront
# branchés au temps 2 : d'ici là, l'indemnité est bornée à 1 000 (table de 166).

const C = preload("res://commandes/diplomatie/commun.gd")
const D = preload("res://simulation/diplomatie.gd")
const T = preload("res://simulation/diplomatie_textes.gd")

static func refus(monde, c):
	var r := C.refus(monde, c, "contre", true)
	if r != "":
		return r
	var gold = c.donnees.get("or", 0)
	if not (gold is int or (gold is float and gold == floorf(gold))) or absf(gold) > D.INDEMNITE_MAX:
		return T.INDEMNITE_INVALIDE
	if not D.en_guerre(monde.etat.diplomatie, c.donnees.par, c.donnees.contre):
		return T.PAS_EN_GUERRE
	return ""

static func contexte(e: Dictionary, a: String, b: String, gold: int) -> Dictionary:
	var g: Dictionary = e.guerres.get(D.cle(a, b), {})
	var ennemis := D.ennemis(e, b).filter(func(x): return D.COURONNES.has(x))
	var p := D.partenaire(e, a)
	return {"jour": e.jour, "depuis": e.jour - e.depuis.get(D.cle(a, b), e.jour),
		"forces": {a: 1, b: 1}, "villes": [], "termes": {"c": {}, "or": gold},
		"guerre": {"a": g.get("par", a), "b": b if g.get("par", a) == a else a, "d0": g.get("debut", e.jour), "ba": [], "bb": []},
		"ennemis_de_s": ennemis, "union": [a, p] if p != "" else []}

static func executer(monde, c) -> void:
	var e: Dictionary = monde.etat.diplomatie
	var a: String = c.donnees.par
	var b: String = c.donnees.contre
	var gold := int(c.donnees.get("or", 0))
	C.marquer_delai(e, a, b)
	var j := D.juge_paix(b, a, contexte(e, a, b, gold))
	var raisons: Array = j.raisons.filter(func(x): return x[1] < -3)
	raisons.sort_custom(func(x, y): return x[1] < y[1])
	e.reponses[a] = "" if j.accepte else ", ".join(raisons.slice(0, 2).map(func(x): return x[0]))
	if j.accepte:
		D.faire_paix(e, a, b)
