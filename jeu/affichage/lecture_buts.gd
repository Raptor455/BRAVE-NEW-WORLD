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

# {p, nom, score, verdict, titre, buts, reste, fin, chute}
static func vue(monde, p: String) -> Dictionary:
	var e := Buts.etat(monde, p)
	if e.is_empty():
		return {}
	var f := Buts.fin(monde)
	var verdict: String = f.s[p].verdict if not f.is_empty() and f.s.has(p) else Couronne.verdict(e.score)
	var j := Buts.jours_restants(monde)
	var reste: String = T.ans % (j / Temps.JOURS_PAR_AN) if j >= 2 * Temps.JOURS_PAR_AN else (T.an if j >= Temps.JOURS_PAR_AN else T.mois % ceili(j / 30.0))
	var c := Buts.chute(monde, p)
	return {"p": p, "nom": nom(p), "score": e.score, "verdict": verdict, "titre": seuil(verdict).titre,
		"texte_verdict": seuil(verdict).texte, "buts": e.buts, "reste": reste, "fin": f,
		"chute": "" if c < 0 else T.chute % [Buts.Carte.lieu(str(Donnees.lire("puissances").puissances[p].capitale)).get("nom", ""), Temps.texte_date(c)],
		"titre_fin": "" if f.is_empty() else (T.fin_titres[f.raison] % seuil(verdict).titre if f.raison == "1713" else T.fin_titres.get(f.raison, ""))}

# [{p, nom, couleur, score, faits, verdict}]
static func classement(monde) -> Array:
	var f := Buts.fin(monde)
	return Buts.rang(monde).map(func(r): return {"p": r.p, "nom": nom(r.p), "couleur": couleur(r.p).to_html(false),
		"score": r.score, "faits": r.faits,
		"verdict": seuil(f.s[r.p].verdict if not f.is_empty() and f.s.has(r.p) else Couronne.verdict(r.score)).titre})

# {an0, an1, series: {p: {couleur, points: [[an, score]]}}} ; vide sous deux relevés.
static func courbe(monde) -> Dictionary:
	var h := Buts.historique(monde)
	if h.size() < 2:
		return {}
	var series := {}
	for p in Buts.puissances():
		series[p] = {"couleur": couleur(p).to_html(false), "points": h.map(func(x): return [int(x.an), int(x.s.get(p, 0))])}
	return {"an0": int(h[0].an), "an1": int(h[-1].an), "series": series}
