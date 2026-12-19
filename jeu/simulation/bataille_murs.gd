extends RefCounted

# L'assaut d'une place joué sur le champ (blocs 021 et 044 de l'ancien jeu,
# carte de bataille de place) :
#   - une enceinte entoure la ville du défenseur, au nord du champ, avec ses
#     portes (une face à l'assaillant) et, si le siège l'a ouverte, une brèche ;
#   - les murs arrêtent tout le monde ; le défenseur passe par ses portes,
#     l'assaillant seulement par une brèche ou une porte ouverte ;
#   - l'infanterie de l'assaillant escalade (13 s de montée, 9 s avec des
#     échelles), plus lentement et en perdant des hommes sous les défenseurs du
#     rempart ; en haut, un défenseur tout proche repousse l'échelle 6 fois sur 10 ;
#   - l'infanterie lourde enfonce une porte fermée (28 s de coups) ;
#   - un carré de l'assaillant qui tient 12 s le poste intérieur d'une porte
#     l'ouvre ; tenir seul 60 s le centre de la ville la prend : la garnison
#     lâche pied ;
#   - sur le rempart, les pertes du défenseur sont divisées par la force des murs
#     (×murs en défense et moral +25 % s'y ajoutent, posés dans Bataille.ouvrir) ;
#     un grimpeur perd 50 % de plus ; dans la ville, on va moins vite (×0,75,
#     ×0,5 à cheval) et on ne charge pas.
#
# L'état est dans b.terrain.murs ; une bataille sans cette clé n'est pas touchée.
#   murs : {cx, cy, pts: [[x, y]] (enceinte fermée), k (force des murs), monte (s),
#           def (camp du défenseur), cap (s tenues au centre), prise,
#           portes: [{x, y, nx, ny (vers l'intérieur), s (côté), t0, t1, genre « porte »
#                    ou « breche », pv, ouverte, px, py (poste), tenue (s)}]}

const R = preload("res://simulation/bataille_regles.gd")

const RAYON := [150.0, 200.0, 260.0, 320.0]   # m, par taille de la place
const FACE := 810.0          # y de la face de l'enceinte tournée vers l'assaillant
const REMPART := 26.0        # largeur du rempart (m)
const MONTEE := 13.0         # s pour escalader
const ECHELLES := 0.7
const PORTE_PV := 28.0       # s de coups de bélier
const POSTE := 12.0          # s pour ouvrir une porte depuis son poste
const POSTE_R := 32.0
const CENTRE := 60.0         # s pour prendre la ville
const CENTRE_R := 70.0
const MORAL := 1.25

static func batir(t: Dictionary, taille: int, graine: int, k: float, breche: bool, echelles: bool) -> void:
	var r: float = RAYON[clampi(taille, 0, RAYON.size() - 1)]
	var cx := 1700.0
	var cy := FACE - r * cos(PI / 11.0)
	var n := 11
	var pts := []
	for i in n:
		# les deux premiers coins encadrent la face tournée vers l'assaillant
		var a := PI / 2.0 + TAU * (i + 0.5) / n + (0.0 if i == 0 or i == n - 1 else (_hache(graine, i) - 0.5) * 0.25)
		var q := r if i == 0 or i == n - 1 else r * (0.9 + 0.18 * _hache(graine, i + 40))
		pts.append([cx + cos(a) * q, cy + sin(a) * q])
	var m := {"cx": cx, "cy": cy, "pts": pts, "k": k, "monte": MONTEE * (ECHELLES if echelles else 1.0),
		"def": 1, "cap": 0.0, "prise": false, "portes": []}
	# portes : face à l'assaillant (sud), au nord, à l'est et à l'ouest (grandes places)
	var vus := []
	for a in ([PI / 2.0, -PI / 2.0, 0.0, PI] if taille >= 2 else [PI / 2.0, -PI / 2.0, 0.0]):
		var s := _cote_vers(m, a)
		if s in vus:
			continue
		vus.append(s)
		_ouvrir_dans(m, s, 0.5, 16.0, "porte")
	if breche:
		var s := (_cote_vers(m, PI / 2.0) + 1) % n
		_ouvrir_dans(m, s, 0.55, 26.0, "breche")
	t["murs"] = m

# Le côté dont le milieu est le plus près de l'angle a (vu du centre).
static func _cote_vers(m: Dictionary, a: float) -> int:
	var best := 0
	var bd := 9.0
	for s in m.pts.size():
		var p := _seg(m, s)
		var d := absf(R.ecart_angle(atan2((p[1] + p[3]) / 2.0 - m.cy, (p[0] + p[2]) / 2.0 - m.cx), a))
		if d < bd:
			bd = d
			best = s
	return best

static func _ouvrir_dans(m: Dictionary, s: int, t: float, demi: float, genre: String) -> void:
	var p := _seg(m, s)
	var n := _normale(m, s)
	var l := Vector2(p[2] - p[0], p[3] - p[1]).length()
	var x: float = p[0] + (p[2] - p[0]) * t
	var y: float = p[1] + (p[3] - p[1]) * t
	m.portes.append({"x": x, "y": y, "nx": n.x, "ny": n.y, "s": s, "t0": t - demi / l, "t1": t + demi / l,
		"genre": genre, "pv": PORTE_PV, "ouverte": genre == "breche", "tenue": 0.0,
		"px": x + n.x * (REMPART + 22.0), "py": y + n.y * (REMPART + 22.0)})

static func _seg(m: Dictionary, s: int) -> Array:
	var a: Array = m.pts[s]
	var b: Array = m.pts[(s + 1) % m.pts.size()]
	return [float(a[0]), float(a[1]), float(b[0]), float(b[1])]

# Normale du côté s, vers l'intérieur.
static func _normale(m: Dictionary, s: int) -> Vector2:
	var p := _seg(m, s)
	var n := Vector2(-(p[3] - p[1]), p[2] - p[0]).normalized()
	if n.dot(Vector2(float(m.cx) - (p[0] + p[2]) / 2.0, float(m.cy) - (p[1] + p[3]) / 2.0)) < 0.0:
		n = -n
	return n

static func _hache(g: int, i: int) -> float:
	var h := (g * 374761393 + i * 668265263) & 0x7FFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	return float(h & 0xFFFF) / 65535.0

# ---------------------------------------------------------------- géométrie

static func dans_la_ville(m: Dictionary, x: float, y: float) -> bool:
	var c := false
	var pts: Array = m.pts
	var j := pts.size() - 1
	for i in pts.size():
		var yi := float(pts[i][1])
		var yj := float(pts[j][1])
		if (yi > y) != (yj > y) and x < (float(pts[j][0]) - float(pts[i][0])) * (y - yi) / (yj - yi) + float(pts[i][0]):
			c = not c
		j = i
	return c

static func _dist_seg(p: Array, x: float, y: float) -> float:
	var v := Vector2(p[2] - p[0], p[3] - p[1])
	var t := clampf(Vector2(x - p[0], y - p[1]).dot(v) / v.length_squared(), 0.0, 1.0)
	return Vector2(p[0] + v.x * t - x, p[1] + v.y * t - y).length()

# Sur le rempart : entre la face extérieure et le bord intérieur d'un côté.
static func sur_rempart(m: Dictionary, x: float, y: float) -> bool:
	for s in m.pts.size():
		var p := _seg(m, s)
		if _dist_seg(p, x, y) >= REMPART + 6.0:
			continue
		var k := Vector2(x - p[0], y - p[1]).dot(_normale(m, s))
		if k > -4.0 and k < REMPART + 6.0:
			return true
	return false

static func _ouverte_pour(m: Dictionary, g: Dictionary, camp: int) -> bool:
	return g.genre == "breche" or bool(g.ouverte) or camp == int(m.def)

# Premier mur plein coupé par le trajet a → b pour ce camp : {s, t, u, porte}
# ({} si la voie est libre). porte : l'indice de la porte fermée heurtée, ou -1.
static func barre(m: Dictionary, ax: float, ay: float, bx: float, by: float, camp: int) -> Dictionary:
	var best := {}
	for s in m.pts.size():
		var p := _seg(m, s)
		var rx := bx - ax
		var ry := by - ay
		var sx: float = p[2] - p[0]
		var sy: float = p[3] - p[1]
		var den := rx * sy - ry * sx
		if absf(den) < 1e-9:
			continue
		var qx: float = p[0] - ax
		var qy: float = p[1] - ay
		var t := (qx * sy - qy * sx) / den
		var u := (qx * ry - qy * rx) / den
		if t < 0.0 or t > 1.0 or u < 0.0 or u > 1.0:
			continue
		var porte := -1
		var libre := false
		for i in m.portes.size():
			var g: Dictionary = m.portes[i]
			if int(g.s) == s and u >= float(g.t0) and u <= float(g.t1):
				if _ouverte_pour(m, g, camp):
					libre = true
				else:
					porte = i
		if libre:
			continue
		if best.is_empty() or t < float(best.t):
			best = {"s": s, "t": t, "u": u, "porte": porte}
	return best

# Défenseurs debout sur le rempart à moins de d mètres de (x, y).
static func _defenseurs(b: Dictionary, m: Dictionary, x: float, y: float, d: float) -> int:
	var k := 0
	for e in b.carres:
		if e.camp != int(m.def) or e.mort or e.deroute:
			continue
		if Vector2(e.x - x, e.y - y).length() < d and sur_rempart(m, e.x, e.y):
			k += 1
	return k

# ---------------------------------------------------------------- déploiement

# Les défenseurs sur le rempart et dans les rues derrière ; l'assaillant hors des
# murs, à 250 m au moins de la face.
static func poster(b: Dictionary) -> void:
	var m: Dictionary = b.terrain.murs
	var front := -1.0e9
	var bas := 1.0e9
	for u in b.carres:
		if u.camp == int(m.def):
			front = maxf(front, u.y)
		else:
			bas = minf(bas, u.y)
	var dy := (FACE - 30.0) - front
	var r: float = FACE - float(m.cy)
	for u in b.carres:
		if u.camp == int(m.def):
			u.y += dy
			u.x = clampf(u.x, float(m.cx) - r * 0.8, float(m.cx) + r * 0.8)
			var k := 0
			while not dans_la_ville(m, u.x, u.y) and k < 40:
				u.x += (float(m.cx) - u.x) * 0.15
				u.y += (float(m.cy) - u.y) * 0.15
				k += 1
		elif bas < FACE + 250.0:
			u.y += FACE + 250.0 - bas

# ---------------------------------------------------------------- mouvements

# Le trajet vers (tx, ty) est barré : marcher vers la porte ou la brèche qui
# coûte le moins (une porte fermée coûte 220 m de plus, et seule l'infanterie
# lourde de l'assaillant l'enfonce). Rend [x, y] ou [] (pas de détour).
static func par_la_porte(b: Dictionary, u: Dictionary, tx: float, ty: float) -> Array:
	var m: Dictionary = b.terrain.murs
	var bl := barre(m, u.x, u.y, tx, ty, u.camp)
	if bl.is_empty():
		return []
	var g0: String = R.T(u).genre
	var belier: bool = u.camp != int(m.def) and g0 == "inf"
	var direct := Vector2(tx - u.x, ty - u.y).length()
	var best := []
	var bc := 1.0e18
	for g in m.portes:
		var ouverte := _ouverte_pour(m, g, u.camp)
		if not ouverte and not (belier and g.genre == "porte"):
			continue
		var cote := signf((u.x - g.x) * g.nx + (u.y - g.y) * g.ny)
		if cote == 0.0:
			cote = 1.0
		var o1: float = REMPART + 40.0 if cote > 0.0 else 40.0
		var o2: float = 40.0 if cote > 0.0 else REMPART + 40.0
		var ax: float = g.x + g.nx * cote * o1
		var ay: float = g.y + g.ny * cote * o1
		var bx: float = g.x - g.nx * cote * o2
		var by: float = g.y - g.ny * cote * o2
		var da := Vector2(ax - u.x, ay - u.y).length()
		var c := da + o1 + o2 + Vector2(tx - bx, ty - by).length() + (0.0 if ouverte else 220.0)
		if c < bc and c < direct * 2.6 + 600.0:
			bc = c
			best = [bx, by] if da < 24.0 or not ouverte and da < 60.0 else [ax, ay]
	return best

# Après le pas : les rues ralentissent, les murs arrêtent ; l'assaillant enfonce
# les portes ou escalade. avant : {id: [x, y]} positions au début du pas.
static func apres_pas(b: Dictionary, avant: Dictionary, dt: float) -> void:
	var m: Dictionary = b.terrain.murs
	var mel: int = b._mel
	b._mel = -1
	for u in b.carres:
		if u.mort or not avant.has(u.id):
			continue
		var p0: Array = avant[u.id]
		if p0[0] == u.x and p0[1] == u.y:
			continue
		var t := R.T(u)
		var en_ville := dans_la_ville(m, u.x, u.y)
		if en_ville and not u.deroute:
			var k := 0.5 if t.cavalerie else 0.75
			u.x = p0[0] + (u.x - p0[0]) * k
			u.y = p0[1] + (u.y - p0[1]) * k
			if u.contacts.is_empty():
				u.elan = 0.0
		var bl := barre(m, p0[0], p0[1], u.x, u.y, u.camp)
		if bl.is_empty():
			u["monte"] = 0.0
			continue
		var assaillant: bool = u.camp != int(m.def) and not u.deroute
		var x1: float = u.x
		var y1: float = u.y
		u.x = p0[0]
		u.y = p0[1]
		u.v = 0.0
		if assaillant and int(bl.porte) >= 0 and t.genre == "inf":
			var g: Dictionary = m.portes[int(bl.porte)]
			g.pv = float(g.pv) - dt
			if float(g.pv) <= 0.0:
				_ouvrir(b, g, "porte")
		elif assaillant and (t.genre == "inf" or t.genre == "skirm"):
			_monter(b, m, u, bl, p0, x1, y1, dt)
	b._mel = mel
	_tenir(b, m, dt)

static func _monter(b: Dictionary, m: Dictionary, u: Dictionary, bl: Dictionary, p0: Array, x1: float, y1: float, dt: float) -> void:
	var s := int(bl.s)
	var n := _normale(m, s)
	var ix: float = p0[0] + (x1 - p0[0]) * float(bl.t)
	var iy: float = p0[1] + (y1 - p0[1]) * float(bl.t)
	var lx := ix + n.x * 12.0
	var ly := iy + n.y * 12.0
	var k := mini(3, _defenseurs(b, m, lx, ly, 36.0))
	if int(u.get("monte_s", -1)) != s:
		u["monte"] = 0.0
	u["monte_s"] = s
	u["monte"] = float(u.get("monte", 0.0)) + dt / (1.0 + 0.35 * k)
	u["monte_t"] = b.temps
	var def: float = R.T(u).defense
	if k > 0:
		R._pertes_base(b, u, 1.1 * k * dt / def * 1.5)   # ×1,5 du grimpeur
		u.sous_feu = 1.0
		u.moral -= 0.05 * k * dt
		if u.moral <= 0.0 and not u.deroute and not u.mort:
			R.deroute(b, u)
	if u.mort or u.deroute or float(u.monte) < float(m.monte):
		return
	if _defenseurs(b, m, lx, ly, 20.0) > 0 and R.hasard(b) < 0.6:
		u.monte = float(m.monte) * 0.45
		u.moral -= 0.25
		R._pertes_base(b, u, 3.0 / def * 1.5)
		if not u.mort and u.moral <= 0.0 and not u.deroute:
			R.deroute(b, u)
		if b.temps - float(m.get("repousse_t", -99.0)) > 6.0:
			m["repousse_t"] = b.temps
			_annoncer(b, "echelle", u.camp)
		return
	u.monte = 0.0
	u.x = ix + n.x * (REMPART * 0.4 + 2.0)
	u.y = iy + n.y * (REMPART * 0.4 + 2.0)
	if not u.get("a_pris_pied", false):
		u["a_pris_pied"] = true
		_annoncer(b, "rempart", u.camp)

static func _ouvrir(b: Dictionary, g: Dictionary, comment: String) -> void:
	if bool(g.ouverte):
		return
	g.ouverte = true
	g.pv = 0.0
	_annoncer(b, comment, 1 - int(b.terrain.murs.def))

# Postes de porte (12 s) et centre de la ville (60 s).
static func _tenir(b: Dictionary, m: Dictionary, dt: float) -> void:
	if m.prise:
		return
	var de := int(m.def)
	for g in m.portes:
		if g.genre != "porte" or bool(g.ouverte):
			continue
		var tient := false
		var conteste := false
		for u in b.carres:
			if u.mort or u.deroute:
				continue
			if Vector2(u.x - g.px, u.y - g.py).length() > POSTE_R or not dans_la_ville(m, u.x, u.y):
				continue
			if u.camp == de:
				conteste = true
			else:
				tient = true
		g.tenue = clampf(float(g.tenue) + dt * (-1.0 if conteste else (1.0 if tient else -0.5)), 0.0, POSTE)
		if float(g.tenue) >= POSTE:
			_ouvrir(b, g, "acces")
	var a := 0
	var d := 0
	for u in b.carres:
		if u.mort or u.deroute:
			continue
		if Vector2(u.x - float(m.cx), u.y - float(m.cy)).length() < CENTRE_R:
			if u.camp == de:
				d += 1
			else:
				a += 1
	if a > 0 and d == 0:
		m.cap = float(m.cap) + dt
	elif d > 0 and a == 0:
		m.cap = maxf(0.0, float(m.cap) - dt * 0.5)
	if float(m.cap) >= CENTRE:
		m.prise = true
		_annoncer(b, "prise", 1 - de)
		for u in b.carres:
			if u.camp == de and not u.mort and not u.deroute:
				R.deroute(b, u)

# Pertes : un défenseur sur le rempart ÷ murs ; un grimpeur ×1,5.
static func k_pertes(b: Dictionary, e: Dictionary) -> float:
	var m: Dictionary = b.terrain.murs
	if e.camp == int(m.def) and sur_rempart(m, e.x, e.y):
		return 1.0 / float(m.k)
	if b.temps - float(e.get("monte_t", -99.0)) < 0.3:
		return 1.5
	return 1.0

static func _annoncer(b: Dictionary, k: String, camp: int) -> void:
	if not b.has("annonces"):
		b["annonces"] = []
	b.annonces.append({"t": b.temps, "k": "murs_" + k, "camp": camp, "quoi": ""})
	if b.annonces.size() > 10:
		b.annonces.pop_front()
