extends RefCounted

# Chaîne de commandement et renforts sur le champ (bloc 012 « Échelle » et bloc
# 015 de l'ancien jeu).
#
# Chefs (b.chefs) : chaque général chevauche avec un régiment de son armée (le
# plus fort de cavalerie, sinon d'infanterie). Près de lui (320 m, 420 m pour le
# chef du camp), un carré engagé (au contact ou sous le feu) regagne 0,35 de moral
# par seconde (+0,05 par étoile ; moitié pour les autres armées du camp si c'est
# le chef). Si son carré tombe ou fuit : −15 de moral pour son armée, −10 pour
# tout le camp si c'est le chef.
#   b.chefs : [{camp, carre, carres, st, chef, nom, gid, tombe, tue}]
#
# Renforts (b.attente) : une armée qui rejoint la bataille attend hors du champ
# et entre à son heure par le bord qui fait face à sa position réelle, en
# colonnes de quatre régiments, puis marche 220 m vers le champ.
#   b.attente : [{camp, t, x, y, dx, dy, armee, nom, regs: [{type, hommes, k, mod}]}]
#   b.entres  : [[armée, [carrés], rang, type, modèle]] régiments entrés, que bataille.gd
#               reporte dans inst.regs

const R = preload("res://simulation/bataille_regles.gd")
const Types = preload("res://simulation/bataille_types.gd")
const Champ = preload("res://simulation/bataille_champ.gd")

const RAYON := 320.0
const RAYON_CHEF := 420.0
const GAIN := 0.35
const GAIN_ETOILE := 0.05
const CHUTE_ARMEE := 15.0
const CHUTE_CAMP := 10.0

# ---------------------------------------------------------------- chefs

# Pose le général de chaque armée sur un de ses carrés. armees : [{camp, carres,
# st, chef (vrai pour le chef du camp), nom, gid}].
static func installer(b: Dictionary, armees: Array) -> void:
	b["chefs"] = []
	for a in armees:
		ajouter(b, a)

static func ajouter(b: Dictionary, a: Dictionary) -> void:
	var cs: Array = a.carres
	if cs.is_empty():
		return
	if not b.has("chefs"):
		b["chefs"] = []
	b.chefs.append({"camp": int(a.camp), "carre": _monture(b, cs), "carres": cs.duplicate(), "st": int(a.st),
		"chef": bool(a.chef), "nom": String(a.nom), "gid": String(a.gid), "tombe": false, "tue": false})

# Carré du général : le plus fort de cavalerie, sinon d'infanterie, sinon le premier.
static func _monture(b: Dictionary, cs: Array) -> int:
	var force := func(i: int) -> float:
		var u: Dictionary = b.carres[i]
		return float(u.hommes) * float(R.T(u).attaque)
	for genres in [["cav", "lcav"], ["inf"]]:
		var m := -1
		for i in cs:
			if String(Types.TYPES[b.carres[i].type].genre) in genres and (m < 0 or force.call(i) > force.call(m)):
				m = i
		if m >= 0:
			return m
	return int(cs[0])

static func pas(b: Dictionary, dt: float) -> void:
	for o in b.chefs:
		var g: Dictionary = b.carres[int(o.carre)]
		if o.tombe:
			continue
		if g.mort or g.deroute:
			o.tombe = true
			o.tue = g.mort and not g.sorti
			for i in o.carres:
				_frapper(b, b.carres[int(i)], CHUTE_ARMEE)
			if o.chef:
				for u in b.carres:
					if u.camp == o.camp and not o.carres.has(u.id):
						_frapper(b, u, CHUTE_CAMP)
			Champ.annoncer(b, "chef_tue" if o.tue else "chef_fuit", int(o.camp), String(o.nom))
			continue
		var r: float = RAYON_CHEF if o.chef else RAYON
		var k := (GAIN + GAIN_ETOILE * int(o.st)) * dt
		for u in b.carres:
			if u.camp != o.camp or u.id == g.id or u.mort or u.deroute:
				continue
			if u.contacts.is_empty() and u.sous_feu <= 0.0:
				continue
			if absf(u.x - g.x) > r or absf(u.y - g.y) > r or Vector2(u.x - g.x, u.y - g.y).length() > r:
				continue
			var plein: float = R.T(u).moral * R.md(u, "m")
			if o.carres.has(u.id):
				u.moral = minf(plein, u.moral + k)
			elif o.chef:
				u.moral = minf(plein, u.moral + k * 0.5)

static func _frapper(b: Dictionary, u: Dictionary, k: float) -> void:
	if u.mort or u.deroute:
		return
	u.moral -= k
	if u.moral <= 0.0:
		R.deroute(b, u)

# Chefs tombés (tués) et chefs en fuite ou dont le carré a fui, par gid.
static func bilan(b: Dictionary) -> Dictionary:
	var tues := []
	var fuis := []
	for o in b.get("chefs", []):
		if String(o.gid) == "":
			continue
		if o.tue:
			tues.append(String(o.gid))
		elif o.tombe:
			fuis.append(String(o.gid))
	return {"tues": tues, "fuis": fuis}

# ---------------------------------------------------------------- renforts

# Point du bord du champ dans la direction (dx, dy) vue du centre (edgeIn).
static func bord(dx: float, dy: float) -> Array:
	var l := Vector2(dx, dy).length()
	if l < 1e-6:
		return [Champ.CX, R.HAUTEUR - 80.0, 0.0, 1.0]
	dx /= l
	dy /= l
	var x0 := 80.0
	var x1 := R.LARGEUR - 80.0
	var y0 := 80.0
	var y1 := R.HAUTEUR - 80.0
	var t := 1.0e9
	if dx > 1e-6: t = minf(t, (x1 - Champ.CX) / dx)
	if dx < -1e-6: t = minf(t, (x0 - Champ.CX) / dx)
	if dy > 1e-6: t = minf(t, (y1 - Champ.CY) / dy)
	if dy < -1e-6: t = minf(t, (y0 - Champ.CY) / dy)
	return [Champ.CX + dx * t, Champ.CY + dy * t, dx, dy]

# Met une armée en attente : elle entrera au temps t (s de bataille) par le bord
# qui fait face à (fx, fy), sa position vue du champ.
# general : {st, nom, gid} du chef de l'armée, {} sans chef.
static func attendre(b: Dictionary, camp: int, t: float, fx: float, fy: float, armee: String, nom: String, regs: Array, general := {}) -> void:
	var e := bord(fx - Champ.CX, fy - Champ.CY)
	if not b.has("attente"):
		b["attente"] = []
	b.attente.append({"camp": camp, "t": t, "x": e[0], "y": e[1], "dx": e[2], "dy": e[3], "armee": armee, "nom": nom, "regs": regs, "general": general})

# Vrai si le camp attend encore des renforts (la déroute générale l'épargne).
static func en_route(b: Dictionary, camp: int) -> bool:
	for r in b.get("attente", []):
		if int(r.camp) == camp:
			return true
	return false

# Fait entrer les renforts dont l'heure est venue ; un camp qui n'a plus personne
# sur le champ appelle aussitôt les siens.
static func entrer(b: Dictionary) -> void:
	if b.get("attente", []).is_empty():
		return
	var debout := [false, false]
	for u in b.carres:
		if not u.mort and not u.deroute:
			debout[u.camp] = true
	for r in b.attente.duplicate():
		if b.temps >= float(r.t) or not debout[int(r.camp)]:
			b.attente.erase(r)
			_arrive(b, r)

static func _arrive(b: Dictionary, r: Dictionary) -> void:
	var ang := atan2(-float(r.dy), -float(r.dx))
	var tx := -sin(ang)
	var ty := cos(ang)
	var par := 4
	var n: int = r.regs.size()
	if not b.has("entres"):
		b["entres"] = []
	var tous := []
	for i in n:
		var rg: Dictionary = r.regs[i]
		var rang := i / par
		var m := mini(par, n - rang * par)
		var off := (i % par - (m - 1) / 2.0) * 100.0
		var dep := 40.0 + rang * 80.0
		var x: float = clampf(float(r.x) - float(r.dx) * dep + tx * off, 30.0, R.LARGEUR - 30.0)
		var y: float = clampf(float(r.y) - float(r.dy) * dep + ty * off, 30.0, R.HAUTEUR - 30.0)
		var carres := R.regiment(b, int(r.camp), String(rg.type), x, y, ang)
		var plein := float(Types.hommes_regiment(String(rg.type)))
		var k := clampf(float(rg.hommes) / plein, 0.0, 1.0) if plein > 0.0 else 0.0
		for c in carres:
			var u: Dictionary = b.carres[c]
			u.hommes *= k
			u.engages = u.hommes
			u.recharge = R.hasard(b) * 1.5
			var md: Dictionary = rg.get("mod", {})
			if not md.is_empty():
				u.moral *= float(md.get("m", 1.0))
				u["mod"] = md.duplicate()
			if rg.has("leg"):
				u["leg"] = rg.leg.duplicate()     # régiment légendaire : surnom et étendard
			u.ordre = R.ordre_marche(u.x - float(r.dx) * 220.0, u.y - float(r.dy) * 220.0, ang)
		b.entres.append([String(r.armee), carres, int(rg.k), String(rg.type), str(rg.get("modele", ""))])
		tous.append_array(carres)
	var g: Dictionary = r.get("general", {})
	if not g.is_empty():
		ajouter(b, {"camp": int(r.camp), "carres": tous, "st": int(g.st), "chef": false, "nom": String(g.nom), "gid": String(g.gid)})
	Champ.annoncer(b, "renforts", int(r.camp), String(r.nom))
