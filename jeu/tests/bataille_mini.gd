extends RefCounted

# Mini-batailles de référence (tests/references/bataille-mini.json), jouées
# par la résolution automatique (simulation/bataille_auto.gd), dont le plan est
# celui de l'outil outils/regles/bataille-mini.cjs.

const Types = preload("res://simulation/bataille_types.gd")

const Auto = preload("res://simulation/bataille_auto.gd")

# Joue une bataille de la référence avec une graine ; rend vainqueur, durée et pertes.
static func jouer(def: Dictionary, graine: int) -> Dictionary:
	var terrain := {"collines": def.terrain.get("hills", []), "forets": def.terrain.get("forests", [])}
	var depart := [0.0, 0.0]
	for camp in 2:
		for a in def.armees[camp]:
			depart[camp] += Types.hommes_regiment(a.type)
	var b := Auto.resoudre(def.armees, def.plans, terrain, graine, false)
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
