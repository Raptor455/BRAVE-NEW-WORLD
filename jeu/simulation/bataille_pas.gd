extends RefCounted

# Pas de temps de la bataille Pike & Shot (pas fixe, 0,1 s dans les références).
# Ordre dans le pas, celui de l'ancien jeu (cahier, bataille-portage.md) :
# caracole ; contacts, élan, mêlée ; par carré fuite ou marche, tir ;
# projectiles ; fin ; séparation ; fatigue ; fumée, vent, hérisson, dragons,
# choc contre les piques, retranchements.

const R = preload("res://simulation/bataille_regles.gd")
const Champ = preload("res://simulation/bataille_champ.gd")
const Murs = preload("res://simulation/bataille_murs.gd")
const Chefs = preload("res://simulation/bataille_chefs.gd")

const HER_T := 4.0
const DIG_T := 38.0
const DRAG_PIED := 3.0
const DRAG_SELLE := 2.0
const BORD_N := 20.0
const BORD_S := R.HAUTEUR - 20.0

static func pas(b: Dictionary, dt: float) -> void:
	if b.has("attente"):
		Chefs.entrer(b)
	var cs: Array = b.carres
	for u in cs:
		if not u.mort and u.veut_carac and R.T(u).cavalerie and R.T(u).tir != null:
			_caracole(b, u)
	b.temps += dt
	var vifs := []
	for u in cs:
		if not u.mort:
			vifs.append(u)
	for u in vifs:
		u.contacts_avant = u.contacts.size()
		u.contacts = []
	_contacts(vifs)
	# Tenir : un carré au contact, sans ordre de marche, ne se laisse pas repousser.
	var tenus := []
	for u in vifs:
		if u.tenue == "tenir" and not u.deroute and not u.contacts.is_empty() and not (u.ordre != null and u.ordre.type == "marche"):
			tenus.append([u, u.x, u.y])
	var champ: bool = b.terrain.has("riviere") or not b.terrain.get("marais", []).is_empty() or b.terrain.has("murs")
	var avant := {}
	if champ:
		for u in vifs:
			avant[u.id] = [u.x, u.y]
	for u in vifs:
		var t := R.T(u)
		if u.contacts_avant == 0 and not u.contacts.is_empty() and u.a_bouge and t.charge > 1.0 and not u.deroute:
			u.elan = 4.0 if u.courait else 2.0
			u.elan_k = t.charge if u.courait else 1.0 + (t.charge - 1.0) * 0.4
		u.elan = maxf(0.0, u.elan - dt)
		u.sous_feu = maxf(0.0, u.sous_feu - dt)
	Champ.surprendre(b)
	for u in vifs:
		if not u.mort:
			R.melee(b, u, dt)
	# carrés debout de chaque camp : rien ne meurt ni ne lâche pied pendant la boucle
	# qui suit (les tirs n'arrivent qu'avec leurs projectiles)
	var debout := [[], []]
	for u in vifs:
		if not u.mort and not u.deroute:
			debout[u.camp].append(u)
	for u in vifs:
		if u.mort:
			continue
		var t := R.T(u)
		if u.deroute:
			_fuir(b, u, dt, debout[1 - u.camp])
			u.a_bouge = true
			continue
		if not u.contacts.is_empty():
			var e: Dictionary = cs[u.contacts[0]]
			tourner(b, u, atan2(e.y - u.y, e.x - u.x), t.rotation * 0.25, dt)
			u.moral -= 0.12 * dt
			u.bouge = false
			u.courait = false
			var o = u.ordre
			if o != null and o.type == "marche" and t.genre != "inf":
				var veut := atan2(o.y - u.y, o.x - u.x)
				if absf(R.ecart_angle(veut, atan2(e.y - u.y, e.x - u.x))) > 1.6:
					tourner(b, u, veut, t.rotation, dt)
					u.x += cos(veut) * t.vitesse * R.md(u, "s") * 0.5 * dt
					u.y += sin(veut) * t.vitesse * R.md(u, "s") * 0.5 * dt
					u.moral -= 2.0 * dt
		else:
			_marcher(b, u, dt)
			if u.sous_feu <= 0.0:
				u.moral = minf(t.moral * R.md(u, "m"), u.moral + 0.8 * dt)
		u.a_bouge = u.bouge
		R.tirer(b, u, dt)
		u.prof = R.SQ * (0.45 + 0.55 * R.frac(u))
		u.x = maxf(R.SQ / 3.0, minf(R.LARGEUR - 20.0, u.x))
		if not u.deroute:
			u.y = clampf(u.y, BORD_N, BORD_S)
	_tenues(b, vifs, tenus, dt)
	var restants := []
	for p in b.projectiles:
		p.t += dt
		if p.t >= p.duree:
			R.impact(b, p)
		else:
			restants.append(p)
	b.projectiles = restants
	if champ:
		Champ.apres_pas(b, avant, dt)
		if b.terrain.has("murs"):
			Murs.apres_pas(b, avant, dt)
	if b.get("vue", false):
		Champ.voir(b, dt)
	if not b.get("chefs", []).is_empty():
		Chefs.pas(b, dt)
	_fin(b)
	R.separer(b)
	if b.generale.active:
		_deroute_generale(b)
	_fatigue(b, dt)
	_apres(b, dt)

# ---------- postures (Tenir, Pousser, Repli) ----------

# Mouvements propres aux postures, repris de l'ancien moteur (013, « ordres de
# combat ») : Pousser avance au contact à 13 % de la vitesse et fait reculer
# l'ennemi en face (dont le moral s'use), sauf s'il tient ; Repli recule à 40 %
# face à l'ennemi, qui suit s'il ne tient pas, et use le moral du régiment.
static func _tenues(b: Dictionary, vifs: Array, tenus: Array, dt: float) -> void:
	var cs: Array = b.carres
	for h in tenus:
		var u: Dictionary = h[0]
		if not u.mort and not u.deroute:
			u.x = h[1]
			u.y = h[2]
	for u in vifs:
		if u.mort or u.deroute or u.tenue == "":
			continue
		if u.tenue == "tenir":
			var o = u.ordre
			if o != null and o.type == "attaque" and not int(o.cible) in u.contacts and R.dist(cs[int(o.cible)], u) > 60.0:
				u.ordre = null
			continue
		if u.contacts.is_empty():
			continue
		var dir := Vector2.from_angle(float(u.ang))
		if u.tenue == "pousser":
			if u.contacts.any(func(i): return cs[i].tenue == "tenir" and not cs[i].deroute):
				continue
			var v: float = R.T(u).vitesse * 0.13 * dt
			u.x += dir.x * v
			u.y += dir.y * v
			for i in u.contacts:
				var e: Dictionary = cs[i]
				if e.mort or e.deroute:
					continue
				if (e.x - u.x) * dir.x + (e.y - u.y) * dir.y > 0.0:
					var k := 0.5 if e.tenue == "pousser" else 1.0
					e.x = clampf(e.x + dir.x * v * k, R.SQ / 3.0, R.LARGEUR - 20.0)
					e.y = clampf(e.y + dir.y * v * k, BORD_N, BORD_S)
				e.moral -= 0.7 * dt
				if e.moral <= 0.0:
					R.deroute(b, e)
		elif u.tenue == "repli":
			var v: float = R.T(u).vitesse * 0.4 * dt
			u.x -= dir.x * v
			u.y -= dir.y * v
			u.moral -= 0.2 * dt
			for i in u.contacts:
				var e: Dictionary = cs[i]
				if e.mort or e.deroute or e.tenue == "tenir":
					continue
				if (e.x - u.x) * dir.x + (e.y - u.y) * dir.y > 0.0:
					e.x -= dir.x * v
					e.y -= dir.y * v
		u.x = clampf(u.x, R.SQ / 3.0, R.LARGEUR - 20.0)
		u.y = clampf(u.y, BORD_N, BORD_S)

# ---------- contacts ----------

static func _points(u: Dictionary) -> Array:
	var px := -sin(u.ang)
	var py := cos(u.ang)
	var h := R.SQ * 0.42
	return [Vector2(u.x, u.y), Vector2(u.x + px * h, u.y + py * h), Vector2(u.x - px * h, u.y - py * h)]

static func _dist_rect(u: Dictionary, p: Vector2) -> float:
	var c := cos(u.ang)
	var s := sin(u.ang)
	var rx: float = p.x - u.x
	var ry: float = p.y - u.y
	var lx := rx * c + ry * s
	var ly := -rx * s + ry * c
	return Vector2(maxf(0.0, absf(lx) - u.prof / 2.0), maxf(0.0, absf(ly) - R.SQ / 2.0)).length()

static func au_contact(a: Dictionary, c: Dictionary) -> bool:
	var r := R.SQ + 30.0
	var dx: float = a.x - c.x
	var dy: float = a.y - c.y
	if dx > r or dx < -r or dy > r or dy < -r:
		return false
	if Vector2(dx, dy).length() > r:
		return false
	for p in _points(c):
		if _dist_rect(a, p) < c.prof / 2.0 + 5.0:
			return true
	for p in _points(a):
		if _dist_rect(c, p) < a.prof / 2.0 + 5.0:
			return true
	return false

# Paires de carrés ennemis au contact, cherchées par une grille ; chaque liste
# reste dans l'ordre des rangs (comme le parcours de toutes les paires).
static func _contacts(vifs: Array) -> void:
	var cell := R.SQ + 31.0
	var grille := {}
	for i in vifs.size():
		var u: Dictionary = vifs[i]
		var k := Vector2i(floori(u.x / cell), floori(u.y / cell))
		if not grille.has(k):
			grille[k] = []
		grille[k].append(i)
	for i in vifs.size():
		var a: Dictionary = vifs[i]
		var cx := floori(a.x / cell)
		var cy := floori(a.y / cell)
		for di in range(-1, 2):
			for dj in range(-1, 2):
				var k := Vector2i(cx + di, cy + dj)
				if not grille.has(k):
					continue
				for j in grille[k]:
					if j <= i:
						continue
					var c: Dictionary = vifs[j]
					if a.camp != c.camp and au_contact(a, c):
						a.contacts.append(c.id)
						c.contacts.append(a.id)
	for u in vifs:
		if u.contacts.size() > 1:
			u.contacts.sort()

# ---------- déplacement ----------

# Rotation avec élan : accélère, puis freine en approchant de l'angle voulu.
static func tourner(b: Dictionary, u: Dictionary, cible: float, vit: float, dt: float) -> float:
	var diff := R.ecart_angle(cible, u.ang)
	var acc := vit * 2.4
	if u.av_t == null or b.temps - u.av_t > 0.12:
		u.av = 0.0
	u.av_t = b.temps
	if absf(diff) < 0.004:
		u.av = 0.0
		u.ang = cible
		return 0.0
	var veut := signf(diff) * minf(vit, sqrt(2.0 * acc * absf(diff)))
	u.av += clampf(veut - u.av, -acc * dt, acc * dt)
	var st: float = u.av * dt
	if absf(st) > absf(diff) or st * diff < 0.0 and absf(diff) < 0.05:
		st = diff
		u.av = 0.0
	u.ang += st
	return absf(diff - st)

static func _accel(u: Dictionary, cible: float, d: float, frein: bool, dt: float) -> void:
	var t := R.T(u)
	var a: float = t.vitesse * R.md(u, "s") / (2.0 if t.cavalerie else (0.8 if t.genre == "skirm" else 1.2))
	if frein:
		cible = minf(cible, sqrt(2.0 * a * 1.4 * maxf(0.0, d - 2.0)) + 2.5)
	u.v += clampf(cible - u.v, -a * 1.6 * dt, a * dt)

static func _arret(u: Dictionary) -> void:
	u.bouge = false
	u.v = 0.0

static func _marcher(b: Dictionary, u: Dictionary, dt: float) -> void:
	var t := R.T(u)
	if u.veut_h or u.herisson > 0.05:
		_arret(u)
		return
	var o = u.ordre
	if t.dragons:
		if o != null and o.type == "attaque" and not b.carres[o.cible].mort and R.dist(b.carres[o.cible], u) < t.tir.portee * 0.85:
			var c: Dictionary = b.carres[o.cible]
			tourner(b, u, atan2(c.y - u.y, c.x - u.x), t.rotation, dt)
			_arret(u)
			return
		if not u.a_cheval:
			if o == null or o.type == "marche" and Vector2(o.x - u.x, o.y - u.y).length() < 5.0:
				u.remonte_t = 0.0
				if o != null and o.get("face") != null:
					if tourner(b, u, o.face, t.rotation, dt) < 0.02:
						u.ordre = null
				else:
					u.ordre = null
				_arret(u)
				return
			u.remonte_t += dt
			_arret(u)
			if u.remonte_t < DRAG_SELLE:
				return
			u.a_cheval = true
			u.remonte_t = 0.0
	if t.arme_a_feu and o != null and o.type == "attaque" and not b.carres[o.cible].mort \
			and (t.genre == "art" or (t.genre == "inf" or t.genre == "skirm") and not o.get("course", false)) and u.feu != "hold":
		var c: Dictionary = b.carres[o.cible]
		var d := R.dist(c, u) - R.SQ / 3.0
		if d < t.tir.portee * (0.9 if t.genre == "art" else 0.6):
			tourner(b, u, atan2(c.y - u.y, c.x - u.x), t.rotation, dt)
			_arret(u)
			return
	var x0: float = u.x
	var y0: float = u.y
	if b.terrain.has("murs") and o != null and not u.deroute and _par_la_porte(b, u, t, dt):
		Champ.ralentir(b, u, x0, y0)
		return
	if b.terrain.has("riviere") and o != null and _par_le_passage(b, u, t, dt):
		Champ.ralentir(b, u, x0, y0)
		return
	_marcher_base(b, u, t, dt)
	if t.foret and u.bouge and R.en_foret(b, u):
		u.x = x0 + (u.x - x0) * 1.6
		u.y = y0 + (u.y - y0) * 1.6
	if b.terrain.has("relief"):
		Champ.ralentir(b, u, x0, y0)

# Le trajet droit coupe l'eau : marcher vers le passage (bloc 023, route). Le
# détour est recalculé chaque seconde (toutes les 4 s pendant qu'on le suit).
# Vrai si le pas a été fait ici.
static func _par_le_passage(b: Dictionary, u: Dictionary, t: Dictionary, dt: float) -> bool:
	var o: Dictionary = u.ordre
	var tx: float
	var ty: float
	if o.type == "attaque":
		var c: Dictionary = b.carres[o.cible]
		if c.mort:
			return false
		tx = c.x
		ty = c.y
	else:
		tx = o.x
		ty = o.y
	var w = u.get("detour")
	if w == null or b.temps - float(u.get("detour_t", -99.0)) > (4.0 if w is Array and not w.is_empty() else 1.2):
		w = Champ.detour(b, u, tx, ty)
		u["detour"] = w
		u["detour_t"] = b.temps
	if w == null:
		return false
	if w.is_empty():
		# aucun passage : on attend sur la rive
		_arret(u)
		return true
	var p: Array = w[0]
	if Vector2(p[0] - u.x, p[1] - u.y).length() < 18.0:
		w.pop_front()
		if w.is_empty():
			u["detour"] = null
			return false
		p = w[0]
	u.ordre = R.ordre_marche(p[0], p[1], null, o.get("course", false))
	_marcher_base(b, u, t, dt)
	u.ordre = o
	return true

# Le trajet droit coupe l'enceinte : marcher vers la porte ou la brèche.
static func _par_la_porte(b: Dictionary, u: Dictionary, t: Dictionary, dt: float) -> bool:
	var o: Dictionary = u.ordre
	var tx: float = o.x if o.type != "attaque" else b.carres[o.cible].x
	var ty: float = o.y if o.type != "attaque" else b.carres[o.cible].y
	if o.type == "attaque" and b.carres[o.cible].mort:
		return false
	var p := Murs.par_la_porte(b, u, tx, ty)
	if p.is_empty():
		return false
	u.ordre = R.ordre_marche(p[0], p[1], null, o.get("course", false))
	_marcher_base(b, u, t, dt)
	u.ordre = o
	return true

static func _marcher_base(b: Dictionary, u: Dictionary, t: Dictionary, dt: float) -> void:
	u.bouge = false
	var o = u.ordre
	if o == null:
		u.v = 0.0
		return
	var tx: float
	var ty: float
	if o.type == "attaque":
		var c: Dictionary = b.carres[o.cible]
		if c.mort:
			u.ordre = null
			return
		tx = c.x
		ty = c.y
		if t.genre == "skirm" and Vector2(tx - u.x, ty - u.y).length() < t.tir.portee * 0.85:
			tourner(b, u, atan2(ty - u.y, tx - u.x), t.rotation, dt)
			return
	else:
		tx = o.x
		ty = o.y
	var dx: float = tx - u.x
	var dy: float = ty - u.y
	var d := Vector2(dx, dy).length()
	if o.type == "marche" and d < 3.0:
		u.v = 0.0
		if o.get("face") != null:
			if tourner(b, u, o.face, t.rotation, dt) < 0.02:
				u.ordre = null
		else:
			u.ordre = null
		return
	var veut := atan2(dy, dx)
	var diff := absf(R.ecart_angle(veut, u.ang))
	var court: bool = o.get("course", false)
	u.courait = court
	var sp: float = t.vitesse * R.md(u, "s") * (R.RUN if court else 1.0) * (0.55 if R.en_foret(b, u) else 1.0) * (0.85 if R.sur_colline(b, u) else 1.0)
	if o.type == "marche" and diff > 2.3 and d < 160.0 and not t.cavalerie:
		_accel(u, sp * 0.45, d, true, dt)
		var st := minf(u.v * dt, d)
		u.x += dx / d * st
		u.y += dy / d * st
		u.bouge = st > 0.0
		if o.get("face") != null:
			tourner(b, u, o.face, t.rotation, dt)
		return
	tourner(b, u, veut, t.rotation, dt)
	var d2 := R.ecart_angle(veut, u.ang)
	var ad := absf(d2)
	var f := 1.0 if ad < 0.25 else maxf(0.0, cos(minf(PI / 2.0, (ad - 0.25) * (1.1 if t.cavalerie else 1.6))))
	_accel(u, sp * f, d, o.type == "marche", dt)
	if u.v > 0.05:
		var h: float = u.ang + clampf(d2, -0.3, 0.3)
		var st := minf(u.v * dt, d)
		u.x += cos(h) * st
		u.y += sin(h) * st
		u.bouge = true

static func _plus_proche(u: Dictionary, liste: Array):
	var m = null
	var md := 1.0e9
	for e in liste:
		var d := R.dist(e, u)
		if d < md:
			md = d
			m = e
	return m

# Déroute : demi-tour sur place, puis fuite vers son bord ; ralliement une fois.
static func _fuir(b: Dictionary, u: Dictionary, dt: float, ennemis: Array) -> void:
	var t := R.T(u)
	u.fuite_t += dt
	var ax := 0.0
	var ay: float = (BORD_S + 100.0 if u.camp == 0 else BORD_N - 100.0) - u.y
	var l := Vector2(ax, ay).length()
	if l == 0.0:
		l = 1.0
	ax /= l
	ay /= l
	var n = _plus_proche(u, ennemis)
	if n != null:
		var dx: float = u.x - n.x
		var dy: float = u.y - n.y
		var d := Vector2(dx, dy).length()
		if d == 0.0:
			d = 1.0
		if d < 250.0:
			ax += dx / d * 0.8
			ay += dy / d * 0.8
	if u.cap_fuite == null:
		u.cap_fuite = atan2(ay, ax)
	if not u.fuite_droit:
		if absf(R.ecart_angle(u.cap_fuite, u.ang)) > 0.12:
			tourner(b, u, u.cap_fuite, maxf(3.0, t.rotation * 5.0), dt)
			u.bouge = false
		else:
			u.ang = u.cap_fuite
			u.fuite_droit = true
	if u.fuite_droit:
		tourner(b, u, atan2(ay, ax), t.rotation * 0.6, dt)
		var sp: float = t.vitesse * R.md(u, "s") * R.RUN * 1.1
		u.x += cos(u.ang) * sp * dt
		u.y += sin(u.ang) * sp * dt
		u.bouge = true
	var nd := R.dist(n, u) if n != null else 1.0e9
	if not u.rallie and u.fuite_t > 14.0 and nd > 420.0 and R.frac(u) > 0.3:
		u.deroute = false
		u.rallie = true
		u.moral = t.moral * R.md(u, "m") * 0.4
		u.ang = -PI / 2.0 if u.camp == 0 else PI / 2.0
		u.cap_fuite = null
		u.fuite_droit = false
	if u.y < BORD_N - 80.0 or u.y > BORD_S + 80.0:
		u.sorti = true
		u.mort = true

# Caracole : approche au trot à portée de pistolet, tir, demi-tour, rechargement, et on recommence.
static func _caracole(b: Dictionary, u: Dictionary) -> void:
	var o = u.ordre
	if u.deroute or not u.contacts.is_empty():
		u.carac = ""
		return
	var tps: float = b.temps
	if o != null and not o.get("cc", false):
		if o.type == "attaque" and not b.carres[o.cible].mort:
			if u.carac_cible != o.cible or u.carac == "":
				u.carac_cible = o.cible
				u.carac = "approche"
				u.carac_s = tps
				u.carac_o = -9.0
		else:
			u.carac = ""
			u.carac_cible = -1
			return
	if u.carac == "":
		return
	var t: Dictionary = b.carres[u.carac_cible] if u.carac_cible >= 0 else {}
	if t.is_empty() or t.mort or t.deroute:
		u.carac = ""
		u.carac_cible = -1
		if o != null and o.get("cc", false):
			u.ordre = null
		return
	var rg: float = R.T(u).tir.portee
	var dx: float = t.x - u.x
	var dy: float = t.y - u.y
	var d := Vector2(dx, dy).length()
	if d == 0.0:
		d = 1.0
	var a := atan2(dy, dx)
	var mien: bool = o != null and o.get("cc", false)
	if u.carac == "approche":
		if d <= rg * 0.85 + R.SQ / 3.0:
			u.carac = "tir"
			u.carac_s = tps
		else:
			if not mien or tps - u.carac_o > 0.6:
				u.carac_o = tps
				u.ordre = {"type": "marche", "x": t.x - dx / d * rg * 0.7, "y": t.y - dy / d * rg * 0.7, "face": a, "course": true, "cc": true}
			return
	if u.carac == "tir":
		if not mien or o.x != u.carac_x:
			u.carac_x = u.x
			u.ordre = {"type": "marche", "x": u.x, "y": u.y, "face": a, "course": false, "cc": true}
		else:
			o.face = a
		if u.tir_t >= u.carac_s or tps - u.carac_s > 4.0:
			u.carac = "retour"
			u.carac_s = tps
			u.carac_retour = {"x": t.x - dx / d * (rg + 70.0), "y": t.y - dy / d * (rg + 70.0)}
			u.carac_x = null
		else:
			return
	if u.carac == "retour":
		var rb = u.carac_retour if u.carac_retour != null else {"x": u.x, "y": u.y}
		var la: bool = Vector2(rb.x - u.x, rb.y - u.y).length() < 12.0 or tps - u.carac_s > 9.0
		if not la:
			if not mien or o.x != rb.x:
				u.ordre = {"type": "marche", "x": rb.x, "y": rb.y, "face": null, "course": true, "cc": true}
			return
		if not mien or o.get("face") == null:
			u.ordre = {"type": "marche", "x": u.x, "y": u.y, "face": a, "course": false, "cc": true}
		else:
			o.face = a
		if u.recharge <= 1.0:
			u.carac = "approche"
			u.carac_s = tps
			u.carac_o = -9.0

# ---------- fin, fatigue, effets du pas ----------

static func _en_etat(b: Dictionary, camp: int) -> bool:
	for u in b.carres:
		if u.camp == camp and not u.mort and not u.deroute:
			return true
	return false

# Règle de base : la bataille s'arrête dès qu'un camp n'a plus de carré en état de combattre.
# Avec la déroute générale, la fin attend la poursuite (22 s) tant qu'il reste des fuyards.
static func _fin(b: Dictionary) -> void:
	if b.fin != null:
		return
	if not b.get("attente", []).is_empty():
		Chefs.entrer(b)     # un camp sans personne debout appelle ses renforts
	var g: Dictionary = b.generale
	if g.active and g.t > 0.0 and b.temps < g.t + POURSUITE:
		var fuyards := false
		var debout := false
		for u in b.carres:
			if u.mort:
				continue
			if u.deroute:
				fuyards = true
			else:
				debout = true
		if fuyards and debout:
			return
	var p := _en_etat(b, 0)
	var r := _en_etat(b, 1)
	if p and r:
		return
	b.fin = {"vainqueur": 0 if p and not r else (1 if r and not p else -1), "temps": b.temps}

# ---------- déroute générale et poursuite (bloc 013, « une bataille juste ») ----------
# Après 20 s, une armée lâche pied s'il lui reste moins de 42 % des hommes
# engagés en état de combattre (ou moins de 55 % avec un moral moyen sous 34 %)
# et si elle n'a pas 15 % d'hommes de plus que l'autre : tous ses carrés partent
# en déroute, sans ralliement. Le vainqueur poursuit, puis vient la fin.

const FIN_F := 0.42
const FIN_FM := 0.55
const FIN_M := 0.34
const POURSUITE := 22.0

static func _forces(b: Dictionary, camp: int) -> Dictionary:
	var m0 := 0.0
	var m := 0.0
	var mo := 0.0
	var n := 0
	for u in b.carres:
		if u.camp != camp:
			continue
		var t := R.T(u)
		if u.engages < 0.0:
			u.engages = maxf(u.hommes, t.hommes_carre * 0.2)
		m0 += u.engages
		if not u.mort and not u.deroute:
			m += u.hommes
			mo += maxf(0.0, u.moral) / (t.moral * R.md(u, "m"))
			n += 1
	return {"f": m / m0 if m0 > 0.0 else 0.0, "m": m, "mo": mo / n if n > 0 else 0.0, "n": n}

static func _deroute_generale(b: Dictionary) -> void:
	var g: Dictionary = b.generale
	var e := [_forces(b, 0), _forces(b, 1)]
	if g.camp < 0 and b.temps > 20.0:
		for s in 2:
			var a: Dictionary = e[s]
			var o: Dictionary = e[1 - s]
			if a.n == 0 or o.n == 0:
				continue
			if (a.f < FIN_F or a.f < FIN_FM and a.mo < FIN_M) and a.m < o.m * 1.15 and not Chefs.en_route(b, s):
				g.camp = s
				g.t = b.temps
				for u in b.carres:
					if u.camp == s and not u.mort:
						if not u.deroute:
							R.deroute(b, u)
						u.rallie = true
				break
	var w := -1
	if g.camp >= 0:
		w = 1 - g.camp
	elif e[0].n > 0 and e[1].n == 0:
		w = 0
	elif e[1].n > 0 and e[0].n == 0:
		w = 1
	if w < 0:
		if g.camp < 0:
			g.t = 0.0
		return
	if g.t == 0.0:
		g.t = b.temps
	if roundi(b.temps * 10.0) % 8 != 0:
		return
	var fuyards := []
	for f in b.carres:
		if f.camp != w and not f.mort and f.deroute and not f.sorti:
			fuyards.append(f)
	if fuyards.is_empty():
		return
	for u in b.carres:
		if u.camp != w or u.mort or u.deroute or not u.contacts.is_empty() or u.tenue in ["tenir", "repli"]:
			continue
		var o = u.ordre
		if o != null and o.type == "attaque" and not b.carres[o.cible].mort:
			continue
		var t := R.T(u)
		var portee := 520.0 if t.cavalerie else (150.0 if t.genre == "inf" else 0.0)
		var c = null
		for f in fuyards:
			var d := R.dist(f, u)
			if d < portee:
				portee = d
				c = f
		if c != null:
			u.ordre = R.ordre_attaque(c.id, true)

static func _fatigue(b: Dictionary, dt: float) -> void:
	for u in b.carres:
		if u.mort:
			continue
		var t := R.T(u)
		if not u.contacts.is_empty() and not u.deroute:
			var duree := 180.0 * (0.5 + 70.0 / 100.0) / (0.7 if t.doctrine == "defense" else 1.0)
			u.fatigue = minf(1.0, u.fatigue + dt / duree)
		elif u.bouge and u.ordre != null and u.ordre.get("course", false):
			u.fatigue = minf(1.0, u.fatigue + dt / 300.0)
		elif u.fatigue != 0.0:
			u.fatigue = maxf(0.0, u.fatigue - dt / 40.0)

static func _apres(b: Dictionary, dt: float) -> void:
	_fumee(b, dt)
	var v: Dictionary = b.vent
	var wa := atan2(v.y, v.x) + (R.hasard(b) - 0.5) * 0.02 * dt
	var ws := Vector2(v.x, v.y).length()
	v.x = cos(wa) * ws
	v.y = sin(wa) * ws
	b.fumee_t -= dt
	var mesure: bool = b.fumee_t <= 0.0
	if mesure:
		b.fumee_t = 0.25
	for u in b.carres:
		if u.mort:
			continue
		var t := R.T(u)
		if u.bouge:
			u.mouv_t = b.temps
		if R.peut_herisson(u):
			if u.deroute:
				u.veut_h = false
				u.herisson = 0.0
			elif u.veut_h and not u.bouge:
				u.herisson = minf(1.0, u.herisson + dt / HER_T * (0.4 if not u.contacts.is_empty() else 1.0) * (0.8 if t.mixte else 1.0))
			elif not u.veut_h and u.herisson != 0.0:
				u.herisson = maxf(0.0, u.herisson - dt / 2.0)
		if t.dragons:
			if u.bouge or u.deroute:
				u.arret_t = 0.0
			else:
				u.arret_t += dt
			if u.a_cheval and u.arret_t >= DRAG_PIED and u.contacts.is_empty() and not u.deroute:
				u.a_cheval = false
			if u.deroute:
				u.a_cheval = true
		if t.cavalerie and not u.deroute:
			var n: int = u.contacts.size()
			if n > 0 and u.contacts_choc == 0:
				for i in u.contacts:
					var e: Dictionary = b.carres[i]
					if not R.peut_herisson(e) or e.mort:
						continue
					var h: float = e.herisson
					if h > 0.5 or R.T(e).piques and R.face_a(e, u.x, u.y):
						R.pertes(b, u, (4.0 + 10.0 * h) * (1.0 if R.T(e).piques else 0.5))
						R.choc_moral(b, u, 4.0 + 8.0 * h)
			u.contacts_choc = n
		if t.arme_a_feu:
			if u.recharge > 0.0 and u.recharge_max != 0.0:
				u.pret = clampf(1.0 - u.recharge / u.recharge_max, 0.0, 1.0)
			else:
				u.pret = 1.0
		if t.genre == "art" and u.vise != null and u.ordre == null and u.contacts.is_empty() and not u.deroute:
			if tourner(b, u, u.vise, t.rotation, dt) < 0.02:
				u.vise = null
		if mesure:
			u.fumee = R.fumee_en(b, u.x, u.y) if not b.fumee.is_empty() else 0.0
	_retranchements(b, dt)

static func _fumee(b: Dictionary, dt: float) -> void:
	if b.fumee.is_empty():
		return
	var w := Vector2(b.vent.x, b.vent.y).length()
	var reste := []
	for c in b.fumee:
		c.t += dt
		c.x += b.vent.x * dt
		c.y += b.vent.y * dt
		c.r = minf(c.r0 * 3.0, c.r + dt * (0.25 + w * 0.12))
		c.a *= exp(-dt * 2.4 / c.vie)
		if c.t < c.vie and c.a > 0.03:
			reste.append(c)
	b.fumee = reste
	b["_fg"] = null

static func _retranchements(b: Dictionary, dt: float) -> void:
	var fs: Array = b.forts
	for u in b.carres:
		if u.mort:
			continue
		var t := R.T(u)
		if u.veut_creuser:
			if u.deroute or u.bouge or not u.contacts.is_empty():
				u.veut_creuser = false
				u.chantier = -1
			else:
				if u.chantier < 0:
					var o: float = u.prof / 2.0 + 5.0
					var px: float = u.x + cos(u.ang) * o
					var py: float = u.y + sin(u.ang) * o
					for i in fs.size():
						if Vector2(fs[i].x - px, fs[i].y - py).length() < 10.0 and absf(R.ecart_angle(fs[i].ang, u.ang)) < 0.5:
							u.chantier = i
							break
					if u.chantier < 0:
						fs.append({"x": px, "y": py, "ang": u.ang, "w": R.SQ * 1.25, "camp": u.camp, "b": 0.0})
						u.chantier = fs.size() - 1
				var f: Dictionary = fs[u.chantier]
				f.b = minf(1.0, f.b + dt / (DIG_T * (0.8 if t.genre == "art" else 1.0) * (0.6 + 0.4 / maxf(0.3, R.frac(u)))))
				u.creuse = f.b
				if f.b >= 1.0:
					u.veut_creuser = false
					u.chantier = -1
		var best := -1
		if not fs.is_empty() and not u.deroute and not u.bouge:
			var c := cos(u.ang)
			var s := sin(u.ang)
			var lim: float = u.prof / 2.0 + 14.0
			for i in fs.size():
				var f: Dictionary = fs[i]
				if f.b < 0.25:
					continue
				var rx: float = f.x - u.x
				var ry: float = f.y - u.y
				if absf(rx) > 40.0 or absf(ry) > 40.0:
					continue
				var al := rx * c + ry * s
				var lat := absf(ry * c - rx * s)
				if al >= -2.0 and al <= lim and lat < f.w / 2.0 + 2.0 and absf(R.ecart_angle(f.ang, u.ang)) < 0.7 and (best < 0 or f.b > fs[best].b):
					best = i
		u.fort = best
