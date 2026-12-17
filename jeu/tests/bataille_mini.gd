extends RefCounted

# Mini-batailles de référence (tests/references/bataille-mini.json), jouées
# par le moteur Godot avec le plan fixe de l'outil outils/regles/bataille-mini.cjs :
# « attaquer » (chaque carré libre marche sur l'ennemi le plus proche ; la
# cavalerie sauf les dragons court ; les piquiers courent sous 120 m) ou
# « tenir » (hérisson dès le début, personne ne bouge). Ordres redonnés chaque seconde.

const R = preload("res://simulation/bataille_regles.gd")
const P = preload("res://simulation/bataille_pas.gd")

const PAS := 0.1
const DUREE_MAX := 900.0

static func _ordres(b: Dictionary, camp: int, plan: String, debut: bool) -> void:
	var ennemis := []
	for e in b.carres:
		if e.camp != camp and not e.mort and not e.deroute:
			ennemis.append(e)
	for u in b.carres:
		if u.camp != camp or u.mort or u.deroute or R.T(u).genre == "art":
			continue
		if plan == "tenir":
			if debut and R.peut_herisson(u):
				R.fixer_herisson(u, true)
			continue
		if not u.contacts.is_empty() or ennemis.is_empty():
			continue
		var n = null
		var d := 1.0e9
		for e in ennemis:
			var q := R.dist(e, u)
			if q < d:
				d = q
				n = e
		var t := R.T(u)
		var cav: bool = t.cavalerie and not t.dragons
		u.ordre = {"type": "attaque", "cible": n.id, "course": cav or t.piques and d < 120.0}

# Joue une bataille de la référence avec une graine ; rend vainqueur, durée et pertes.
static func jouer(def: Dictionary, graine: int) -> Dictionary:
	var terrain := {"collines": def.terrain.get("hills", []), "forets": def.terrain.get("forests", [])}
	var b := R.nouvelle(terrain, graine)
	for camp in 2:
		for a in def.armees[camp]:
			for i in R.regiment(b, camp, a.type, a.x, a.y, -PI / 2.0 if camp == 0 else PI / 2.0):
				b.carres[i].recharge = R.hasard(b) * 1.5
	var depart := [0.0, 0.0]
	for u in b.carres:
		depart[u.camp] += u.hommes
	var n := 0
	while b.fin == null and b.temps < DUREE_MAX:
		if n % 10 == 0:
			for camp in 2:
				_ordres(b, camp, def.plans[camp], n == 0)
		P.pas(b, PAS)
		n += 1
	var pertes := depart.duplicate()
	for u in b.carres:
		pertes[u.camp] -= u.hommes
	return {"graine": graine, "vainqueur": -1 if b.fin == null else b.fin.vainqueur, "duree": b.temps, "pertes": pertes}

# Joue une bataille sur les graines 1 à n et la compare aux fourchettes de
# l'ancien jeu : la moyenne de la durée et des pertes de chaque camp doit
# tomber entre le minimum et le maximum de la référence, et le vainqueur le
# plus fréquent doit être le même (sauf bataille symétrique : chaque camp gagne
# au moins une fois sur cinq). Rend {ok, texte}.
static func comparer(def: Dictionary, n: int) -> Dictionary:
	var ref: Dictionary = def.sur_20_graines
	var v := {0: 0, 1: 0, -1: 0}
	var somme := {"duree": 0.0, "p0": 0.0, "p1": 0.0}
	for g in range(1, n + 1):
		var r := jouer(def, g)
		v[r.vainqueur] += 1
		somme.duree += r.duree
		somme.p0 += r.pertes[0]
		somme.p1 += r.pertes[1]
	var moy := {"duree": somme.duree / n, "pertes_camp0": somme.p0 / n, "pertes_camp1": somme.p1 / n}
	var ok := true
	var texte := "%s sur %d graines : victoires %d / %d / %d (réf. %d / %d / %d)" % [def.id, n, v[0], v[1], v[-1],
		ref.victoires.camp0, ref.victoires.camp1, ref.victoires.sans_vainqueur]
	for k in moy:
		var dans: bool = moy[k] >= ref[k].min and moy[k] <= ref[k].max
		ok = ok and dans
		texte += "\n  %s : moyenne %.1f, réf. %.1f à %.1f%s" % [k, moy[k], ref[k].min, ref[k].max, "" if dans else "  HORS FOURCHETTE"]
	if def.id == "feu-de-ligne":
		ok = ok and v[0] * 5 >= n and v[1] * 5 >= n
	else:
		var attendu := 0 if ref.victoires.camp0 >= ref.victoires.camp1 else 1
		ok = ok and v[attendu] * 2 > n
	return {"ok": ok, "texte": texte}
