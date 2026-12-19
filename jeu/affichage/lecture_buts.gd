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

# Situation de la couronne p face aux échéances, comme la page « Échéances » de l'ancien
# écran : {cas, onglet, titre, explication, repere, capitale, bilan, conditions}.
# cas : fin, offre, chute, libre ou utrecht.
static func echeance(monde, p: String) -> Dictionary:
	var v := vue(monde, p)
	if v.is_empty():
		return {}
	var f: Dictionary = v.fin
	var hors := Buts.hors(monde, p)
	var cap_id := str(Donnees.lire("puissances").puissances.get(p, {}).get("capitale", ""))
	var cap_nom := str(Buts.Carte.lieu(cap_id).get("nom", cap_id))
	var c := cas(monde, p)
	var r := {"cas": c, "capitale": "", "capitale_nom": cap_nom, "repere": "", "ligne": "", "onglet": onglet(c)}
	match c:
		"fin", "hors":
			# La raison de cette couronne : la sienne si elle est hors de combat, sinon celle de la partie.
			var raison: String = str(hors.raison) if not hors.is_empty() else str(f.raison)
			if hors.is_empty() and raison in ["capitale", "plus"]:
				raison = "autre"
			r.titre = v.titre_fin if v.titre_fin != "" and raison != "autre" else (T.fin_titres.get(raison, "") if raison != "1713" else "")
			if r.titre == "":
				r.titre = T.titres_echeance.fin
			r.explication = T.explications[raison] % cap_nom if raison == "capitale" else T.explications.get(raison, "")
			if raison == "1713":
				r.repere = T.repere % Buts.repere(p)
			r.ligne = T.archive % [Temps.texte_date(f.get("jour", hors.get("jour", 0))), v.titre, v.score]
		"libre":
			r.titre = T.titres_echeance.libre
			r.explication = T.explications.libre
			r.ligne = T.archive % [Temps.texte_date(f.get("jour", 0)), v.titre, v.score]
		"offre":
			r.titre = T.titres_echeance.offre
			r.explication = T.explications.offre
		"chute":
			r.titre = T.occupee % cap_nom
			r.explication = T.explications.chute
			r.ligne = T.delai % Temps.texte_date(Buts.chute(monde, p) + Temps.JOURS_PAR_AN)
			r.capitale = cap_id
		_:
			r.titre = T.titres_echeance.utrecht
			r.explication = T.explications.utrecht
			r.ligne = T.prochain % Temps.texte_date(Buts.prochain_releve(monde))
	r.bilan = Buts.bilan(monde, p)
	r.conditions = conditions(v)
	return r

# Cas des échéances, lecture légère (sans bilan) : fin, hors, libre, offre, chute ou utrecht.
static func cas(monde, p: String) -> String:
	if Buts.libre(monde) >= 0:
		return "libre"
	if not Buts.fin(monde).is_empty():
		return "fin"
	if not Buts.hors(monde, p).is_empty():
		return "hors"
	if Buts.offre(monde, p):
		return "offre"
	if Buts.chute(monde, p) >= 0:
		return "chute"
	return "utrecht"

static func onglet(c: String) -> String:
	return T.verdict if c in ["fin", "hors"] else (T.decision if c == "offre" else T.echeances)

# Seuils des données, du plus bas au plus haut : « Paix honorable 45 pts · Victoire 70 · … ».
static func seuils() -> String:
	var l: Array = Buts.donnees().seuils.filter(func(x): return int(x.points) > 0)
	l.sort_custom(func(a, b): return a.points < b.points)
	return " · ".join(l.map(func(x): return "%s %d" % [x.titre, int(x.points)]))

static func seuil_bas() -> int:
	var l: Array = Buts.donnees().seuils.filter(func(x): return int(x.points) > 0).map(func(x): return int(x.points))
	return l.min() if not l.is_empty() else 0

# Prochain seuil à franchir, ou le verdict arrêté.
static func conditions(v: Dictionary) -> String:
	if not v.fin.is_empty():
		return T.arrete
	var seuils: Array = Buts.donnees().seuils.duplicate()
	seuils.sort_custom(func(a, b): return a.points < b.points)
	for s in seuils:
		if int(v.score) < int(s.points):
			return T.seuil % [s.titre, int(s.points) - int(v.score)]
	return T.seuil_franchi

# Détail du but i de p : {nom, texte, mesure, eco, motif, reussite, villes: [{id, nom, tenu}]}.
static func detail(monde, p: String, i: int) -> Dictionary:
	var e := Buts.etat(monde, p)
	if e.is_empty() or i < 0 or i >= e.buts.size():
		return {}
	var b: Dictionary = e.buts[i]
	var brut: Dictionary = Buts.donnees().puissances[p].buts[i]
	var fin := not Buts.fin(monde).is_empty()
	var potentiel := 0
	for k in e.buts.size():
		potentiel += 20 if k == i else int(e.buts[k].points)
	var eco: String = T.contribution % b.points if fin else (T.rapporte if b.part >= 1.0 else T.potentiel % mini(100, potentiel))
	var villes := []
	for id in brut.get("lieux", []):
		var l := Buts.Carte.lieu(str(id))
		if not l.is_empty():
			villes.append({"id": str(id), "nom": str(l.nom), "tenu": Buts.Carte.proprietaire(monde, str(id)) == p})
	return {"nom": b.nom, "texte": b.texte, "mesure": b.mesure, "eco": eco, "motif": T.motifs.get(brut.sorte, ""),
		"reussite": T.reussite % Temps.texte_date(b.jour) if b.jour >= 0 else "", "villes": villes}

# Écart d'une puissance q avec p, pour la comparaison du classement.
static func ecart(monde, p: String, q: String) -> String:
	if q == p:
		return T.vous
	var lignes := classement(monde)
	var sp := 0
	var sq := 0
	for l in lignes:
		if l.p == p:
			sp = int(l.score)
		if l.p == q:
			sq = int(l.score)
	if sp == sq:
		return T.egalite
	return T.avance % (sq - sp) if sq > sp else T.retard % (sp - sq)
