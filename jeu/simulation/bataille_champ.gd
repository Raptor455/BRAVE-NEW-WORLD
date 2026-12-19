extends RefCounted

# Le champ de bataille tiré de la campagne, et ce qu'on y voit (blocs 014, 023
# et 078 de l'ancien jeu) :
#   - le cours d'eau qui passe à cet endroit de la carte (données fleuves.json),
#     infranchissable hors des gués et des ponts ; les routes de la carte le
#     franchissent par un pont (grand chemin ou ville proche) ou un gué ;
#   - gué : vitesse ×0,45, pertes ×1,3 ; marais : vitesse ×0,42, pertes ×1,15,
#     pas de charge ; un fuyard qui se jette à l'eau s'y noie ;
#   - pente : frapper vers le bas jusqu'à +18 %, vers le haut jusqu'à −12 %
#     (différence de hauteur / 180 m) ;
#   - vue : on ne tire que sur ce qu'on voit ; un carré dans un bois n'est vu
#     qu'à 160 m ; dans la brume, à 280 m (100 m dans un bois) ; un carré caché
#     depuis moins de 12 s qui arrive au contact retire 18 de moral à ses
#     victimes, avec un élan ×1,25 (surprise).
#
# Tout est dans b.terrain (riviere, marais, relief, chemins) et dans b.vue /
# b.brume ; une bataille sans ces clés (les 81 cas de référence) n'est pas touchée.
#   terrain.riviere : {nom, hw (demi-largeur, m), pts: [[x, y]], passages: [{x, y, a, k « gue » ou « pont », w}]}
#   terrain.marais  : [{x, y, r}]
#   terrain.relief  : vrai si les collines ont une hauteur (pente au corps à corps)
#   terrain.chemins : [[x, y, x, y…]] routes de la carte qui traversent le champ (dessin)

const R = preload("res://simulation/bataille_regles.gd")
const Donnees = preload("res://simulation/donnees.gd")
const Carte = preload("res://simulation/carte.gd")
const Murs = preload("res://simulation/bataille_murs.gd")

const CX := 1700.0
const CY := 1000.0
const PORTEE_KM := 3.0          # le champ couvre environ 3 km autour de la bataille
const HAUT_COLLINE := 36.0      # m au sommet d'une colline du champ
const VUE_BOIS := 160.0
const VUE_BRUME := 280.0
const VUE_BRUME_BOIS := 100.0
const SURPRISE := 18.0
const SURPRISE_T := 12.0

static var _index := []         # [xmin, ymin, xmax, ymax, rang] des morceaux de fleuve

# ---------------------------------------------------------------- fabrication

# Repère du champ : centre (km) et sens de l'attaque (de l'attaquant vers le
# défenseur, vecteur unitaire en km). Un point de la carte -> [x, y] du champ.
static func vers_champ(p: Array, centre: Array, avant: Array) -> Array:
	var rx: float = (float(p[0]) - float(centre[0])) * 1000.0
	var ry: float = (float(p[1]) - float(centre[1])) * 1000.0
	var droite := [-float(avant[1]), float(avant[0])]
	return [CX + rx * droite[0] + ry * droite[1], CY - (rx * float(avant[0]) + ry * float(avant[1]))]

static func _charger_index() -> void:
	if not _index.is_empty():
		return
	var fl: Array = Donnees.lire("fleuves").get("fleuves", [])
	for k in fl.size():
		var p: Array = fl[k].p
		var a := [1.0e9, 1.0e9, -1.0e9, -1.0e9, k]
		for i in range(0, p.size(), 2):
			a[0] = minf(a[0], p[i])
			a[1] = minf(a[1], p[i + 1])
			a[2] = maxf(a[2], p[i])
			a[3] = maxf(a[3], p[i + 1])
		_index.append(a)

# Ajoute au terrain le cours d'eau, ses passages, les marais et les chemins.
# centre, avant : repère du champ (km) ; graine : méandres et gués ; nature :
# celle du lieu (pas de marais en montagne) ; ville : la bataille se livre sous une
# ville (taille 2 et plus), qui a son pont sur le cours d'eau qui la touche.
static func garnir(t: Dictionary, centre: Array, avant: Array, graine: int, nature: String, ville := false) -> void:
	t["relief"] = true
	t["chemins"] = _chemins(centre, avant)
	var riv := _riviere(centre, avant, graine)
	if not riv.is_empty():
		riv["passages"] = _passages(riv, t.chemins, centre, graine)
		if ville:
			_pont_de_ville(riv)
		t["riviere"] = riv
	t["marais"] = _marais(t, graine, nature)

static func _dans_le_champ(q: Array, marge := 0.0) -> bool:
	return q[0] > -marge and q[0] < R.LARGEUR + marge and q[1] > -marge and q[1] < R.HAUTEUR + marge

# Le plus grand cours d'eau qui traverse le champ (le plus proche du centre à
# ordre égal), rééchantillonné tous les 40 m, avec des méandres tirés de la graine.
static func _riviere(centre: Array, avant: Array, graine: int) -> Dictionary:
	_charger_index()
	var fl: Array = Donnees.lire("fleuves").get("fleuves", [])
	var cx := float(centre[0])
	var cy := float(centre[1])
	var meilleur := {}
	var cle := [99, 1.0e9]
	for a in _index:
		if a[0] > cx + PORTEE_KM or a[2] < cx - PORTEE_KM or a[1] > cy + PORTEE_KM or a[3] < cy - PORTEE_KM:
			continue
		var f: Dictionary = fl[int(a[4])]
		var pts := []
		var p: Array = f.p
		for i in range(0, p.size(), 2):
			pts.append(vers_champ([p[i], p[i + 1]], centre, avant))
		var d := _distance_polyligne(pts, CX, CY)
		if d > 1100.0:
			continue
		if int(f.o) < cle[0] or int(f.o) == cle[0] and d < cle[1]:
			cle = [int(f.o), d]
			meilleur = {"nom": String(f.n), "o": int(f.o), "pts": pts}
	if meilleur.is_empty():
		return {}
	# rééchantillonnage tous les 40 m, en gardant ce qui touche le champ (et 900 m autour)
	var src: Array = meilleur.pts
	var fin := []
	for q in range(1, src.size()):
		var a0: Array = src[q - 1]
		var a1: Array = src[q]
		var l := Vector2(a1[0] - a0[0], a1[1] - a0[1]).length()
		var m := maxi(1, int(ceil(l / 40.0)))
		for s in range(0 if q == 1 else 1, m + 1):
			var pt := [a0[0] + (a1[0] - a0[0]) * s / m, a0[1] + (a1[1] - a0[1]) * s / m]
			if _dans_le_champ(pt, 900.0):
				fin.append(pt)
	if fin.size() < 4:
		return {}
	var hw := 44.0 if int(meilleur.o) <= 2 else (16.0 if int(meilleur.o) == 3 else 10.0)
	# méandres : grande ondulation dont période et amplitude varient doucement
	var n := fin.size()
	var o := []
	var acc := 0.0
	for i in n:
		var pa: Array = fin[maxi(0, i - 1)]
		var pc: Array = fin[mini(n - 1, i + 1)]
		var dx: float = pc[0] - pa[0]
		var dy: float = pc[1] - pa[1]
		var l := maxf(1e-6, Vector2(dx, dy).length())
		if i > 0:
			acc += Vector2(fin[i][0] - fin[i - 1][0], fin[i][1] - fin[i - 1][1]).length()
		var ph := acc / (190.0 + hw * 2.5) + _bruit(graine, acc / 900.0) * 5.0
		var amp := (90.0 + hw * 2.2) * (0.55 + 0.9 * _bruit(graine + 7, acc / 1300.0))
		var w := sin(ph) * amp + sin(ph * 2.3 + 1.7) * amp * 0.22
		o.append([fin[i][0] - dy / l * w, fin[i][1] + dx / l * w])
	for k in 3:
		for i in range(1, n - 1):
			o[i] = [(o[i - 1][0] + o[i][0] * 2.0 + o[i + 1][0]) / 4.0, (o[i - 1][1] + o[i][1] * 2.0 + o[i + 1][1]) / 4.0]
	var pts := []
	for i in range(0, n, 2):     # un point tous les 80 m suffit
		pts.append([roundf(o[i][0]), roundf(o[i][1])])
	if (n - 1) % 2 != 0:
		pts.append([roundf(o[n - 1][0]), roundf(o[n - 1][1])])
	return {"nom": meilleur.nom, "o": meilleur.o, "hw": hw, "pts": pts}

# Bruit lisse entre 0 et 1, le long d'une abscisse, tiré de la graine.
static func _bruit(graine: int, x: float) -> float:
	var i := int(floor(x))
	var f := x - i
	var a := _hache(graine, i)
	var c := _hache(graine, i + 1)
	f = f * f * (3.0 - 2.0 * f)
	return a + (c - a) * f

static func _hache(g: int, i: int) -> float:
	var h := (g * 374761393 + i * 668265263) & 0x7FFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	return float(h ^ (h >> 16)) / 2147483648.0

# Routes de la carte qui passent dans le champ, en coordonnées du champ.
static func _chemins(centre: Array, avant: Array) -> Array:
	var r := []
	var cx := float(centre[0])
	var cy := float(centre[1])
	for t in Donnees.lire("routes").get("troncons", []):
		if String(t.get("type", "")) in ["mer", "detroit"]:
			continue
		var tr: Array = t.get("trace", [])
		var proche := false
		for i in range(0, tr.size(), 2):
			if absf(tr[i] - cx) < PORTEE_KM + 2.0 and absf(tr[i + 1] - cy) < PORTEE_KM + 2.0:
				proche = true
				break
		if not proche:
			continue
		# on ne garde que ce qui touche le champ (et un point de part et d'autre)
		var qs := []
		for i in range(0, tr.size(), 2):
			qs.append(vers_champ([tr[i], tr[i + 1]], centre, avant))
		var gros := String(t.get("type", "")) in ["via", "route"]
		var c := []
		for i in qs.size():
			var garde := false
			for j in range(maxi(0, i - 1), mini(qs.size(), i + 2)):
				garde = garde or _dans_le_champ(qs[j], 300.0)
			if garde:
				c.append_array([roundf(qs[i][0]), roundf(qs[i][1])])
			elif c.size() >= 4:
				r.append({"p": c, "gros": gros, "a": String(t.a), "b": String(t.b)})
				c = []
			else:
				c = []
		if c.size() >= 4:
			r.append({"p": c, "gros": gros, "a": String(t.a), "b": String(t.b)})
	return r

# Passages : un pont là où une route franchit l'eau (grand chemin, ou ville de
# taille 2 et plus à moins de 3 km), sinon un gué ; puis un gué tous les 1 000
# à 1 600 m le long du cours (au moins deux dans le champ). Un grand fleuve n'a
# pas de gué s'il a un pont dans le champ, un seul sinon (eaux basses).
static func _passages(riv: Dictionary, chemins: Array, centre: Array, graine: int) -> Array:
	var p: Array = riv.pts
	var hw: float = riv.hw
	var res := []
	for c in chemins:
		var q: Array = c.p
		for i in range(2, q.size(), 2):
			for j in range(1, p.size()):
				var x := _croise([q[i - 2], q[i - 1]], [q[i], q[i + 1]], p[j - 1], p[j])
				if x.is_empty() or not _dans_le_champ(x, -150.0):
					continue
				if res.any(func(o): return Vector2(o.x - x[0], o.y - x[1]).length() < 300.0):
					continue
				var pont: bool = c.gros or _ville_proche(c, x, centre)
				var a := atan2(p[j][1] - p[j - 1][1], p[j][0] - p[j - 1][0])
				res.append({"x": roundf(x[0]), "y": roundf(x[1]), "a": snappedf(a, 0.001), "k": "pont" if pont else "gue", "w": 14.0 if c.gros else 9.0 if pont else 30.0})
	var grand := hw >= 40.0
	if grand and res.any(func(o): return o.k == "pont"):
		return res
	var acc := 0.0
	var suivant := 400.0 + _hache(graine, 11) * 700.0
	var idx := []
	for i in range(1, p.size() - 1):
		acc += Vector2(p[i][0] - p[i - 1][0], p[i][1] - p[i - 1][1]).length()
		if acc >= suivant:
			suivant += (1000.0 if hw < 30.0 else 1300.0) + _hache(graine, i) * 600.0
			if _dans_le_champ(p[i], -150.0):
				idx.append(i)
	if idx.size() < 2:
		var pas_ := maxi(1, p.size() / 5)
		for i in range(1, p.size() - 1, pas_):
			if _dans_le_champ(p[i], -150.0) and not idx.has(i):
				idx.append(i)
	if grand:
		idx.sort_custom(func(i, j): return Vector2(p[i][0] - CX, p[i][1] - CY).length() < Vector2(p[j][0] - CX, p[j][1] - CY).length())
		idx = idx.slice(0, 1)
	for i in idx:
		var x: float = p[i][0]
		var y: float = p[i][1]
		if res.any(func(o): return Vector2(o.x - x, o.y - y).length() < 500.0):
			continue
		var a := atan2(p[i + 1][1] - p[i - 1][1], p[i + 1][0] - p[i - 1][0])
		res.append({"x": x, "y": y, "a": snappedf(a, 0.001), "k": "gue", "w": 70.0 if hw > 40.0 else 100.0 if hw > 25.0 else 120.0})
	return res

# Le pont de la ville : au point du cours le plus proche du centre, s'il passe à
# moins de 1 200 m ; il remplace un gué trop proche.
static func _pont_de_ville(riv: Dictionary) -> void:
	var p: Array = riv.pts
	var best := -1
	var bd := 1200.0
	for i in range(1, p.size() - 1):
		var d := Vector2(p[i][0] - CX, p[i][1] - CY).length()
		if d < bd:
			bd = d
			best = i
	if best < 0 or riv.passages.any(func(o): return o.k == "pont" and Vector2(o.x - p[best][0], o.y - p[best][1]).length() < 600.0):
		return
	riv.passages = riv.passages.filter(func(o): return Vector2(o.x - p[best][0], o.y - p[best][1]).length() >= 400.0)
	var a := atan2(p[best + 1][1] - p[best - 1][1], p[best + 1][0] - p[best - 1][0])
	riv.passages.append({"x": float(p[best][0]), "y": float(p[best][1]), "a": snappedf(a, 0.001), "k": "pont", "w": 14.0})

static func _ville_proche(c: Dictionary, _x: Array, _centre: Array) -> bool:
	for id in [c.a, c.b]:
		var l := Carte.lieu(id)
		if not l.is_empty() and int(l.get("taille", 0)) >= 2:
			return true
	return false

static func _croise(a: Array, b: Array, c: Array, d: Array) -> Array:
	var rx: float = b[0] - a[0]
	var ry: float = b[1] - a[1]
	var sx: float = d[0] - c[0]
	var sy: float = d[1] - c[1]
	var den := rx * sy - ry * sx
	if absf(den) < 1e-9:
		return []
	var t: float = ((c[0] - a[0]) * sy - (c[1] - a[1]) * sx) / den
	var u: float = ((c[0] - a[0]) * ry - (c[1] - a[1]) * rx) / den
	if t < 0.0 or t > 1.0 or u < 0.0 or u > 1.0:
		return []
	return [a[0] + rx * t, a[1] + ry * t]

# Marais : au creux des méandres (sol bas et plat, jamais en montagne) ; au pays
# de marais, deux ou trois mares sur les ailes même sans cours d'eau.
static func _marais(t: Dictionary, graine: int, nature: String) -> Array:
	var m := []
	if nature == "montagne":
		return m
	var riv: Dictionary = t.get("riviere", {})
	if not riv.is_empty():
		var p: Array = riv.pts
		for i in range(4, p.size() - 4, 3):
			var a: Array = p[i - 4]
			var c: Array = p[i + 4]
			var q: Array = p[i]
			var cr: float = (q[0] - a[0]) * (c[1] - q[1]) - (q[1] - a[1]) * (c[0] - q[0])
			var l := Vector2(c[0] - a[0], c[1] - a[1]).length()
			if absf(cr) / (l * l + 1.0) < 0.18 or not _dans_le_champ(q, -100.0) or _hache(graine, i * 31) > (0.7 if nature == "marais" else 0.45):
				continue
			if m.any(func(o): return Vector2(o.x - q[0], o.y - q[1]).length() < 900.0):
				continue
			if riv.passages.any(func(o): return Vector2(o.x - q[0], o.y - q[1]).length() < 350.0):
				continue
			var s := signf(cr)
			var nx: float = (c[1] - a[1]) / l * s
			var ny: float = -(c[0] - a[0]) / l * s
			var r := 170.0 + _hache(graine, i) * 110.0
			m.append({"x": roundf(q[0] + nx * (riv.hw + r)), "y": roundf(q[1] + ny * (riv.hw + r)), "r": roundf(r)})
	if nature == "marais" and m.size() < 2:
		for k in 2 + int(_hache(graine, 5) < 0.5):
			var aile := -1.0 if k % 2 == 0 else 1.0
			m.append({"x": roundf(CX + aile * (500.0 + _hache(graine, 20 + k) * 700.0)), "y": roundf(820.0 + _hache(graine, 30 + k) * 360.0),
				"r": roundf(150.0 + _hache(graine, 40 + k) * 120.0)})
	return m

# ---------------------------------------------------------------- lecture du sol

static func _distance_polyligne(pts: Array, x: float, y: float) -> float:
	var best := 1.0e9
	for j in range(1, pts.size()):
		best = minf(best, _proche_segment(pts[j - 1], pts[j], x, y)[0])
	return best

# [distance, px, py, t] du point (x, y) au segment a-b.
static func _proche_segment(a: Array, b: Array, x: float, y: float) -> Array:
	var vx: float = b[0] - a[0]
	var vy: float = b[1] - a[1]
	var l2 := vx * vx + vy * vy
	var t := 0.0 if l2 <= 0.0 else clampf(((x - a[0]) * vx + (y - a[1]) * vy) / l2, 0.0, 1.0)
	var px: float = a[0] + vx * t
	var py: float = a[1] + vy * t
	return [Vector2(x - px, y - py).length(), px, py, t]

# Le cours d'eau au point (x, y) : {} sans rivière, sinon {d, px, py, nx, ny, cote}.
static func eau(b: Dictionary, x: float, y: float) -> Dictionary:
	var riv: Dictionary = b.terrain.get("riviere", {})
	if riv.is_empty():
		return {}
	var p: Array = riv.pts
	var best := []
	var bj := -1
	for j in range(1, p.size()):
		var a: Array = p[j - 1]
		var c: Array = p[j]
		# tri rapide : un segment fait 80 m, on écarte ceux trop loin
		if absf(a[0] - x) > 400.0 and absf(c[0] - x) > 400.0 or absf(a[1] - y) > 400.0 and absf(c[1] - y) > 400.0:
			continue
		var s := _proche_segment(a, c, x, y)
		if best.is_empty() or s[0] < best[0]:
			best = s
			bj = j
	if best.is_empty():
		return {}
	var a: Array = p[bj - 1]
	var c: Array = p[bj]
	var l := maxf(1e-6, Vector2(c[0] - a[0], c[1] - a[1]).length())
	var cr: float = (c[0] - a[0]) * (y - a[1]) - (c[1] - a[1]) * (x - a[0])
	return {"d": best[0], "px": best[1], "py": best[2], "nx": -(c[1] - a[1]) / l, "ny": (c[0] - a[0]) / l, "cote": 1.0 if cr >= 0.0 else -1.0, "hw": float(riv.hw)}

static func dans_l_eau(b: Dictionary, x: float, y: float) -> bool:
	var w := eau(b, x, y)
	return not w.is_empty() and w.d < w.hw

# Le passage (gué ou pont) sous le point (x, y), {} sinon.
static func passage(b: Dictionary, x: float, y: float, marge := 0.0) -> Dictionary:
	var riv: Dictionary = b.terrain.get("riviere", {})
	if riv.is_empty():
		return {}
	for c in riv.passages:
		var ux := cos(float(c.a))
		var uy := sin(float(c.a))
		var dx: float = x - c.x
		var dy: float = y - c.y
		if absf(dx * ux + dy * uy) < float(c.w) / 2.0 + marge and absf(-dx * uy + dy * ux) < float(riv.hw) + 45.0:
			return c
	return {}

# Dans l'eau d'un gué (pas sur un pont) ?
static func au_gue(b: Dictionary, x: float, y: float) -> bool:
	if not dans_l_eau(b, x, y):
		return false
	var c := passage(b, x, y)
	return c.is_empty() or c.k == "gue"

static func au_marais(b: Dictionary, x: float, y: float) -> bool:
	for m in b.terrain.get("marais", []):
		if Vector2(x - m.x, y - m.y).length() < float(m.r):
			return true
	return false

# Hauteur du sol (m) : chaque colline est une bosse de HAUT_COLLINE m.
static func hauteur(b: Dictionary, x: float, y: float) -> float:
	var h := 0.0
	for q in b.terrain.collines:
		var r: float = float(q.r) * 1.25
		var d := Vector2(x - q.x, y - q.y).length()
		if d < r:
			var k := 1.0 - d * d / (r * r)
			h += HAUT_COLLINE * k * k
	return h

# Multiplicateur des pertes du carré e (dans l'eau, au marais, frappé d'en haut).
static func k_pertes(b: Dictionary, e: Dictionary) -> float:
	var t: Dictionary = b.terrain
	var k := 1.0
	if t.has("riviere") and au_gue(b, e.x, e.y):
		k *= 1.3
	elif t.has("marais") and au_marais(b, e.x, e.y):
		k *= 1.15
	if t.get("relief", false) and b._mel >= 0:
		var a: Dictionary = b.carres[b._mel]
		if a.camp != e.camp:
			var dh := hauteur(b, a.x, a.y) - hauteur(b, e.x, e.y)
			k *= 1.0 + clampf(dh / 180.0, -0.12, 0.18)
	if t.has("murs"):
		k *= Murs.k_pertes(b, e)
	return k

# ---------------------------------------------------------------- déplacements

# Détour par le passage le plus court quand le trajet droit coupe l'eau : [] si
# aucun passage (on attend sur la rive), null si la route est libre, sinon les
# points à suivre (approche, traversée).
static func detour(b: Dictionary, u: Dictionary, tx: float, ty: float):
	var riv: Dictionary = b.terrain.get("riviere", {})
	if riv.is_empty():
		return null
	var c0 := passage(b, u.x, u.y)
	if not c0.is_empty():
		var nx := -sin(float(c0.a))
		var ny := cos(float(c0.a))
		var st := signf((tx - c0.x) * nx + (ty - c0.y) * ny)
		if st == 0.0:
			st = 1.0
		var su := signf((u.x - c0.x) * nx + (u.y - c0.y) * ny)
		if su == 0.0:
			su = st
		if st != su or dans_l_eau(b, u.x, u.y):
			var o: float = riv.hw + 30.0
			return [[c0.x + nx * st * o, c0.y + ny * st * o]]
	if not _coupe(riv.pts, u.x, u.y, tx, ty):
		return null
	var best = null
	var bd := 1.0e18
	for c in riv.passages:
		var d := Vector2(c.x - u.x, c.y - u.y).length() + Vector2(tx - c.x, ty - c.y).length()
		if d < bd:
			bd = d
			best = c
	if best == null:
		return []
	var nx := -sin(float(best.a))
	var ny := cos(float(best.a))
	var su := signf((u.x - best.x) * nx + (u.y - best.y) * ny)
	if su == 0.0:
		su = 1.0
	var o: float = riv.hw + 30.0
	return [[best.x + nx * su * o, best.y + ny * su * o], [best.x - nx * su * o, best.y - ny * su * o]]

static func _coupe(pts: Array, ax: float, ay: float, bx: float, by: float) -> bool:
	for j in range(1, pts.size()):
		if not _croise([ax, ay], [bx, by], pts[j - 1], pts[j]).is_empty():
			return true
	return false

# Ralentit le pas qui vient d'être fait (gué, marais).
static func ralentir(b: Dictionary, u: Dictionary, x0: float, y0: float) -> void:
	var k := 1.0
	if b.terrain.has("riviere") and dans_l_eau(b, u.x, u.y):
		k = 0.45
	elif b.terrain.has("marais") and au_marais(b, u.x, u.y):
		k = 0.42
	if k < 1.0:
		u.x = x0 + (u.x - x0) * k
		u.y = y0 + (u.y - y0) * k

# Après le pas : l'eau arrête qui n'est pas à un passage (un fuyard s'y jette et
# s'y noie : 1,2 % de ses hommes par seconde) ; le marais casse la charge.
# avant : {id: [x, y]} positions au début du pas.
static func apres_pas(b: Dictionary, avant: Dictionary, dt: float) -> void:
	var t: Dictionary = b.terrain
	var a_riv := t.has("riviere")
	var a_mar: bool = not t.get("marais", []).is_empty()
	for u in b.carres:
		if u.mort or not avant.has(u.id):
			continue
		if a_mar and u.elan > 0.0 and au_marais(b, u.x, u.y):
			u.elan = 0.0
		if not a_riv:
			continue
		var w := eau(b, u.x, u.y)
		if w.is_empty() or w.d >= w.hw or not passage(b, u.x, u.y).is_empty():
			continue
		var p0: Array = avant[u.id]
		if u.deroute:
			u.x = p0[0] + (u.x - p0[0]) * 0.4
			u.y = p0[1] + (u.y - p0[1]) * 0.4
			R._pertes_base(b, u, R.T(u).hommes_carre * 0.012 * dt * R.T(u).n / R.T(u).k)
			continue
		if not dans_l_eau(b, p0[0], p0[1]) or not passage(b, p0[0], p0[1]).is_empty():
			u.x = p0[0]
			u.y = p0[1]
			u.v = 0.0
		else:
			var o: float = w.hw + 4.0
			u.x = w.px + w.nx * w.cote * o
			u.y = w.py + w.ny * w.cote * o

# ---------------------------------------------------------------- vue et surprise

# Portée à laquelle le carré e est vu (INF par temps clair hors des bois).
static func portee_vue(b: Dictionary, e: Dictionary) -> float:
	var bois := R.en_foret(b, e)
	if b.get("brume", false):
		return VUE_BRUME_BOIS if bois else VUE_BRUME
	return VUE_BOIS if bois else INF

# Met à jour u.vu (vu par le camp d'en face) et u.cache_t (dernier instant caché),
# toutes les 0,25 s.
static func voir(b: Dictionary, dt: float) -> void:
	b["vue_t"] = float(b.get("vue_t", 0.0)) - dt
	if float(b.vue_t) > 0.0:
		return
	b.vue_t = 0.25
	var camps := [[], []]
	for u in b.carres:
		if not u.mort:
			camps[u.camp].append(u)
	for e in b.carres:
		if e.mort:
			continue
		var vu: bool = not e.contacts.is_empty() or e.deroute or float(e.get("revele", -1.0)) > b.temps or b.temps - float(e.tir_t) < 2.0
		if not vu:
			var r := portee_vue(b, e)
			if r == INF:
				vu = true
			else:
				r += R.SQ * 0.4
				for u in camps[1 - e.camp]:
					if absf(u.x - e.x) < r and absf(u.y - e.y) < r and Vector2(u.x - e.x, u.y - e.y).length() < r:
						vu = true
						break
		e["vu"] = vu
		if not vu:
			e["cache_t"] = b.temps

static func vu(b: Dictionary, e: Dictionary) -> bool:
	return not b.get("vue", false) or bool(e.get("vu", true))

static func _cache_recent(b: Dictionary, u: Dictionary) -> bool:
	return u.has("cache_t") and b.temps - float(u.cache_t) < SURPRISE_T

# Surprise : appelée après le calcul des contacts du pas. Un carré caché depuis
# moins de 12 s qui touche l'ennemi (lui à découvert) le frappe de surprise.
static func surprendre(b: Dictionary) -> void:
	if not b.get("vue", false):
		return
	for u in b.carres:
		if u.mort or u.deroute or u.contacts_avant != 0 or u.contacts.is_empty() or u.get("surprise", false) or not _cache_recent(b, u):
			continue
		var victimes := []
		for i in u.contacts:
			var e: Dictionary = b.carres[i]
			if not e.mort and not e.deroute and not _cache_recent(b, e):
				victimes.append(e)
		if victimes.is_empty():
			continue
		u["surprise"] = true
		u["revele"] = b.temps + 6.0
		for e in victimes:
			e.moral -= SURPRISE
			if e.moral <= 0.0:
				R.deroute(b, e)
		if u.elan > 0.0:
			u.elan_k *= 1.25
		annoncer(b, "surprise", u.camp, "bois" if R.en_foret(b, u) else ("brume" if b.get("brume", false) else ""))

# Annonces de la bataille pour l'affichage (renforts, chef tombé, surprise) : les
# dix dernières, {t, k, camp, quoi}.
static func annoncer(b: Dictionary, k: String, camp: int, quoi: String) -> void:
	if not b.has("annonces"):
		b["annonces"] = []
	b.annonces.append({"t": b.temps, "k": k, "camp": camp, "quoi": quoi})
	if b.annonces.size() > 10:
		b.annonces.pop_front()
