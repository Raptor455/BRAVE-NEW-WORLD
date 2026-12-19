extends RefCounted

# Lecture d'une bataille pour son écran : qui le joueur y commande, la liste
# des régiments d'un camp, le bilan final. Ne modifie jamais l'instance.

const Types = preload("res://simulation/bataille_types.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Atelier = preload("res://simulation/atelier.gd")
const TB = preload("res://affichage/ecrans/textes_bataille.gd").T

# Camp (0 ou 1) que le joueur commande dans cette bataille, -1 s'il la regarde.
static func camp_du_joueur(monde, inst: Dictionary, joueur: String) -> int:
	for camp in 2:
		for aid in inst.ids[camp]:
			if Troupes.commande_par(monde, joueur, str(Troupes.armee(monde, str(aid)).get("camp", ""))):
				return camp
	return -1

# Tenue (et drapeau) des régiments levés sur un modèle de l'atelier : premier carré -> tenue.
static func tenues(monde, inst: Dictionary) -> Dictionary:
	var r := {}
	if monde == null:
		return r
	for reg in inst.get("regs", []):
		if reg.size() < 3 or reg[1].is_empty():
			continue
		var u := {}
		if reg.size() > 4:   # modèle noté à l'ouverture de la bataille
			u = {"modele": reg[4]} if str(reg[4]) != "" else {}
		else:                # bataille d'une sauvegarde plus ancienne : le régiment d'aujourd'hui
			var regiments: Array = Troupes.armee(monde, str(reg[0])).get("regiments", [])
			var k := int(reg[2])
			u = regiments[k] if k >= 0 and k < regiments.size() else {}
		var t := Atelier.tenue_du_regiment(monde, u)
		if not t.is_empty():
			r[int(reg[1][0])] = t
	return r

# Régiments d'un camp : [{reg, nom, type, genre, carres, hommes, engages, moral, actifs}].
# reg est le numéro du premier carré ; moral est la moyenne des carrés en ligne.
static func regiments(inst: Dictionary, camp: int) -> Array:
	var b: Dictionary = inst.b
	var liste := []
	var par_type := {}
	for r in inst.regs:
		var ids: Array = r[1]
		if ids.is_empty() or int(b.carres[int(ids[0])].camp) != camp:
			continue
		var type := str(b.carres[int(ids[0])].type)
		par_type[type] = int(par_type.get(type, 0)) + 1
		var f := {"reg": int(ids[0]), "type": type, "rang": par_type[type], "carres": ids,
			"genre": str(Types.TYPES.get(type, {}).get("genre", "inf")),
			"hommes": 0.0, "engages": 0.0, "moral": 0.0, "actifs": 0}
		for i in ids:
			var u: Dictionary = b.carres[int(i)]
			f.engages += float(u.engages)
			if u.mort or u.sorti:
				continue
			f.hommes += float(u.hommes)
			if not u.deroute:
				f.actifs += 1
				f.moral += float(u.moral)
		f.moral = f.moral / f.actifs if f.actifs > 0 else 0.0
		liste.append(f)
	for f in liste:
		var nom := str(Types.Textes.NOMS.get(f.type, f.type))
		f["nom"] = TB.numero % [nom, f.rang] if par_type[f.type] > 1 else nom
		var leg: Dictionary = b.carres[int(f.reg)].get("leg", {})
		if not leg.is_empty():
			f["nom"] = str(leg.n)     # régiment légendaire : son surnom
			f["leg"] = int(leg.c)
	return liste

# Bilan d'un camp, bataille en cours ou finie : {engages, restants, pertes, deroute}.
static func bilan(inst: Dictionary, camp: int) -> Dictionary:
	var r := {"engages": 0.0, "restants": 0.0, "deroute": 0.0}
	for u in inst.b.carres:
		if int(u.camp) != camp:
			continue
		r.engages += float(u.engages)
		if not u.mort:
			r.restants += float(u.hommes)
			if u.deroute or u.sorti:
				r.deroute += float(u.hommes)
	r["pertes"] = r.engages - r.restants
	return r

const Bataille = preload("res://simulation/bataille.gd")
const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")
const Generaux = preload("res://simulation/generaux.gd")

# Ce que montre le conseil de combat (bloc 027, openBattle) pour le camp `moi`
# (0 ou 1) : {date, attaque (vrai si moi attaque), nature, chances (mot), part (0-1),
# camps: [{armees: [noms], compo: ["n × type"], hommes}] dans l'ordre [moi, l'autre]}.
static func conseil(monde, inst: Dictionary, moi: int) -> Dictionary:
	var p := Bataille.chances(monde, inst)
	var part := p if moi == 0 else 1.0 - p
	var mot: String = TB.chances_tres_bonnes if part > 0.75 else (TB.chances_bonnes if part > 0.55 else
		(TB.chances_egales if part > 0.45 else (TB.chances_mauvaises if part > 0.25 else TB.chances_tres_mauvaises)))
	var camps := []
	for c in [moi, 1 - moi]:
		var noms := []
		for aid in inst.ids[c]:
			var a := Troupes.armee(monde, str(aid))
			if not a.is_empty():
				noms.append(str(a.nom))
		var n := {}
		var ordre := []
		for f in regiments(inst, c):
			var nom := str(Types.Textes.NOMS.get(f.type, f.type))
			if not n.has(nom):
				ordre.append(nom)
			n[nom] = int(n.get(nom, 0)) + 1
		camps.append({"armees": noms, "compo": ordre.map(func(x): return TB.compo % [n[x], x]),
			"hommes": bilan(inst, c).restants, "chef": _resume(monde, inst.ids[c])})
	return {"date": Temps.texte_date(float(inst.jour)), "attaque": moi == 0, "chances": mot, "part": part,
		"reco": reconnaissance(inst, moi),
		"nature": str(TB.natures.get(str(inst.get("nature", "plaine")), "")), "camps": camps}

# Reconnaissance du champ (bloc 022, panneau « Terrain » du conseil) : le cours
# d'eau et ses passages, les marais, le temps, les renforts en route. Lignes de texte.
static func reconnaissance(inst: Dictionary, moi: int) -> Array:
	var b: Dictionary = inst.b
	var r := []
	var riv: Dictionary = b.terrain.get("riviere", {})
	if not riv.is_empty():
		var g := 0
		var p := 0
		for c in riv.passages:
			if c.k == "pont":
				p += 1
			else:
				g += 1
		var parts := []
		if g > 0:
			parts.append(TB.reco_gues % g)
		if p > 0:
			parts.append(TB.reco_ponts % p)
		var nom := str(riv.get("nom", ""))
		nom = nom.substr(0, 1).to_upper() + nom.substr(1) if nom != "" else TB.reco_cours
		r.append(TB.reco_eau % [nom, ", ".join(parts) if not parts.is_empty() else TB.reco_sans_passage])
	if b.terrain.has("murs"):
		var m: Dictionary = b.terrain.murs
		var nom := str(Carte.lieu(str(inst.get("lieu", ""))).get("nom", ""))
		r.append((TB.reco_assaut_def if int(m.def) == moi else TB.reco_assaut_att) % [nom, ("%.2f" % float(m.k)).replace(".", ",")])
		if m.portes.any(func(g): return g.genre == "breche"):
			r.append(TB.reco_breche)
	if not b.terrain.get("marais", []).is_empty():
		r.append(TB.reco_marais)
	if b.get("vue", false):
		r.append(TB.reco_brume if b.get("brume", false) else TB.reco_clair)
	for a in b.get("attente", []):
		var s := maxf(0.0, float(a.t) - float(b.temps))
		r.append(TB.reco_renforts % [TB.reco_nous if int(a.camp) == moi else TB.reco_eux, str(a.nom), _duree_courte(s)])
	return r

static func _duree_courte(s: float) -> String:
	return TB.reco_minutes % [int(s) / 60, int(s) % 60] if s >= 60.0 else TB.reco_secondes % int(s)

# Qui commande et dans quel état (bloc 044, sideSummary) : « Nom ★★ (traits) · moral 62 · fatigue 40 % ».
static func _resume(monde, ids: Array) -> String:
	var tete := ""
	var gros := -1.0
	var hommes := 0.0
	var moral := 0.0
	var fatigue := 0.0
	for aid in ids:
		var h := Troupes.effectif(monde, str(aid))
		hommes += h
		moral += Troupes.moral(monde, str(aid)) * h
		fatigue = maxf(fatigue, Bataille.Marche.fatigue(monde, str(aid)))
		if h > gros:
			gros = h
			tete = str(aid)
	if tete == "":
		return ""
	var g := Generaux.chef_de(monde, tete)
	var t := TB.sans_general
	if not g.is_empty():
		var traits: Array = g.get("traits", []).map(func(k): return Generaux.trait_nom(k))
		t = "%s %s%s" % [g.nom, "★".repeat(Generaux.etoiles(g)), "" if traits.is_empty() else " (" + ", ".join(traits) + ")"]
	t += TB.resume_moral % roundi(moral / maxf(hommes, 1.0))
	if fatigue > 20.0:
		t += TB.resume_fatigue % roundi(fatigue)
	return t

# Phrase de suite d'une bataille finie (bloc 023 et registre) : replis, redditions, anéantissements.
static func consequences(monde, e: Dictionary) -> String:
	var r := []
	for aid in e.get("replis", {}):
		var v := str(e.replis[aid])
		var nom := ""
		for c in 2:
			var k: int = e.armees[c].find(aid)
			if k >= 0 and e.has("noms") and k < e.noms[c].size():
				nom = str(e.noms[c][k])
		if nom == "":
			continue
		match v:
			"rendue": r.append(TB.suite_rendue % nom)
			"aneantie": r.append(TB.suite_aneantie % nom)
			"": pass
			_: r.append(TB.suite_repli % [nom, str(Carte.lieu(v).get("nom", v))])
	if str(e.get("issue", "")) == "retraite":
		r.push_front(TB.suite_retraite)
	var a: Dictionary = e.get("assaut", {})
	if not a.is_empty():
		var place := str(Carte.lieu(str(e.get("lieu", ""))).get("nom", ""))
		# la garnison rendue est dite par les prisonniers ; les autres replis restent
		var nom_g := str(e.noms[1][0]) if e.has("noms") and not e.noms[1].is_empty() else ""
		r = r.filter(func(t): return nom_g == "" or not str(t).contains(nom_g))
		r.push_front(TB.suite_prise % [place, roundi(float(a.get("prisonniers", 0)))] if bool(a.get("prise", false)) else TB.suite_tenue % place)
	return " ".join(r)
