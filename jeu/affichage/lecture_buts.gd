extends RefCounted

# Lecture des buts pour l'écran Buts (simulation/buts.gd). Rien n'est écrit.

const Buts = preload("res://simulation/buts.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Donnees = preload("res://simulation/donnees.gd")
const Temps = preload("res://simulation/temps.gd")
const T = preload("res://affichage/textes_buts.gd").T

static func seuil(verdict: String) -> Dictionary:
	for s in Buts.donnees().seuils:
		if s.verdict == verdict:
			return s
	return {"titre": verdict, "texte": ""}

static func nom(p: String) -> String:
	return str(Donnees.lire("puissances").puissances.get(p, {}).get("nom", p))

static func couleur(p: String) -> Color:
	return Color(str(Donnees.lire("puissances").puissances.get(p, {}).get("couleur_css", "#cccccc")))

# Score et verdict : figés à la fin de la partie ; défaite pour une couronne hors de combat.
static func jugement(monde, p: String, score: int) -> Dictionary:
	var f := Buts.fin(monde)
	if not f.is_empty() and f.s.has(p):
		return {"score": int(f.s[p].score), "verdict": str(f.s[p].verdict)}
	if not Buts.hors(monde, p).is_empty():
		return {"score": score, "verdict": "defaite"}
	return {"score": score, "verdict": Couronne.verdict(score)}

# {p, nom, score, verdict, titre, buts, reste, fin, chute}
static func vue(monde, p: String) -> Dictionary:
	var e := Buts.etat(monde, p)
	if e.is_empty():
		return {}
	var f := Buts.fin(monde)
	var r := jugement(monde, p, int(e.score))
	var verdict: String = r.verdict
	var j := Buts.jours_restants(monde)
	var reste: String = T.ans % (j / Temps.JOURS_PAR_AN) if j >= 2 * Temps.JOURS_PAR_AN else T.mois % maxi(1, ceili(j / 30.0))
	# La chute ne se montre que tant qu'il reste l'année pour reprendre la capitale.
	var c := Buts.chute(monde, p) if f.is_empty() and Buts.hors(monde, p).is_empty() else -1
	return {"p": p, "nom": nom(p), "score": r.score, "verdict": verdict, "titre": seuil(verdict).titre,
		"texte_verdict": seuil(verdict).texte, "buts": e.buts, "reste": reste, "fin": f,
		"chute": "" if c < 0 else T.chute % [Buts.Carte.lieu(str(Donnees.lire("puissances").puissances[p].capitale)).get("nom", ""), Temps.texte_date(c)],
		"titre_fin": "" if f.is_empty() else (T.fin_titres[f.raison] % seuil(verdict).titre if f.raison == "1713" else T.fin_titres.get(f.raison, ""))}

# [{p, nom, couleur, score, faits, verdict}]
static func classement(monde) -> Array:
	var l: Array = Buts.rang(monde).map(func(r):
		var x := jugement(monde, r.p, int(r.score))
		return {"p": r.p, "nom": nom(r.p), "couleur": couleur(r.p).to_html(false),
			"score": x.score, "faits": r.faits, "verdict": seuil(x.verdict).titre})
	l.sort_custom(func(a, b): return a.score > b.score or (a.score == b.score and a.p < b.p))
	return l

# {an0, an1, series: {p: {couleur, points: [[an, score]]}}} ; vide sous deux relevés.
static func courbe(monde) -> Dictionary:
	var h := Buts.historique(monde)
	if h.size() < 2:
		return {}
	var series := {}
	for p in Buts.puissances():
		series[p] = {"couleur": couleur(p).to_html(false), "points": h.map(func(x): return [int(x.an), int(x.s.get(p, 0))])}
	return {"an0": int(h[0].an), "an1": int(h[-1].an), "series": series}
