extends RefCounted

# Règles de la bataille Pike & Shot : un champ, des carrés de 16 m, des coups.
# Fonctions pures sur un état de bataille (dictionnaire sauvegardable), sans
# nœud de scène. Cahier : docs/regles/bataille.md ; références : bataille.json.
# Le pas de temps (marche, fuite, fumée, hérisson…) est dans bataille_pas.gd.
#
# Repère : mètres, secondes, radians ; x vers l'est, y vers le sud (nord en haut).
# Camp 0 au sud, il regarde le nord ; camp 1 au nord, il regarde le sud.
# Un carré est désigné par son rang dans b.carres (jamais retiré, marqué mort).

const Types = preload("res://simulation/bataille_types.gd")
const Champ = preload("res://simulation/bataille_champ.gd")

const RUN := 1.55          # vitesse en courant
const CAS := 0.42          # pertes au corps à corps
const MOR := 0.9           # moral perdu par homme perdu
const FUITE := 0.6         # pertes subies par un carré en déroute (bloc 035)
const SQ := 16.0           # côté d'un carré
const LARGEUR := 3200.0
const HAUTEUR := 2000.0
const FUMEE_MAX := 500
const TENUE_ATT := {"tenir": 1.0, "pousser": 1.18, "repli": 0.65}
const TENUE_DEF := {"tenir": 0.7, "pousser": 1.15, "repli": 0.85}
const JAMAIS := -1.0e9

# ---------- état ----------

# Nouvelle bataille. terrain : {collines: [{x, y, r}], forets: [{x, y, r}]}.
# graine : hasard propre à la bataille. tirage >= 0 fixe chaque tirage (tests).
# deroute_generale : false pour la règle de base des références (jusqu'au dernier carré).
static func nouvelle(terrain: Dictionary = {}, graine: int = 1, tirage: float = -1.0, deroute_generale := true) -> Dictionary:
	var b := {
		"temps": 0.0, "carres": [], "projectiles": [], "fumee": [], "forts": [],
		"vent": {"x": 0.0, "y": 0.0}, "fumee_t": 0.0, "fin": null,
		"terrain": {"collines": terrain.get("collines", []), "forets": terrain.get("forets", [])},
		"hasard": graine & 0xFFFFFFFF, "tirage": tirage, "_mel": -1, "_proj": null,
		"generale": {"active": deroute_generale, "camp": -1, "t": 0.0},
	}
	# terrain tiré de la campagne (bataille_champ.gd) : absent des batailles d'essai
	for k in ["riviere", "marais", "relief", "chemins", "murs"]:
		if terrain.has(k):
			b.terrain[k] = terrain[k]
	var a := hasard(b) * PI * 2.0
	var s := 1.5 + hasard(b) * 2.0
	b.vent = {"x": cos(a) * s, "y": sin(a) * s}
	return b

# État à sauvegarder : sans les clés en « _ » (contexte d'un coup, cache de la fumée).
static func vers_dict(b: Dictionary) -> Dictionary:
	var d := b.duplicate(true)
	for k in b:
		if String(k).begins_with("_"):
			d.erase(k)
	return d

static func charger(d: Dictionary) -> Dictionary:
	var b := d.duplicate(true)
	b["_mel"] = -1
	b["_proj"] = null
	b["_fg"] = null
	# Un texte JSON simple ne distingue pas entiers et réels : on rend leur type aux entiers.
	b.hasard = int(b.hasard)
	b.generale.camp = int(b.generale.camp)
	if b.fin != null:
		b.fin.vainqueur = int(b.fin.vainqueur)
	for u in b.carres:
		for k in ENTIERS_CARRE:
			u[k] = int(u[k])
		u.contacts = u.contacts.map(func(i): return int(i))
		if u.ordre != null and u.ordre.has("cible"):
			u.ordre.cible = int(u.ordre.cible)
	for p in b.projectiles:
		for k in ["cible", "src", "rebonds", "touches"]:
			if p.has(k):
				p[k] = int(p[k])
	for f in b.forts:
		f.camp = int(f.camp)
	for o in b.get("chefs", []):
		o.camp = int(o.camp)
		o.carre = int(o.carre)
		o.st = int(o.st)
		o.carres = o.carres.map(func(i): return int(i))
	for r in b.get("attente", []):
		r.camp = int(r.camp)
		for rg in r.regs:
			rg.k = int(rg.k)
	for a in b.get("annonces", []):
		a.camp = int(a.camp)
	for e in b.get("entres", []):
		e[1] = e[1].map(func(i): return int(i))
		e[2] = int(e[2])
	return b

const ENTIERS_CARRE := ["id", "camp", "reg", "contacts_avant", "chantier", "fort", "carac_cible", "contacts_choc", "soutien"]

# Ordres : marcher vers (x, y), en finissant tourné vers face (null : comme il arrive).
static func ordre_marche(x: float, y: float, face = null, course := false) -> Dictionary:
	return {"type": "marche", "x": x, "y": y, "face": face, "course": course}

static func ordre_attaque(cible: int, course := false) -> Dictionary:
	return {"type": "attaque", "cible": cible, "course": course}

# Tirage entre 0 et 1 (mulberry32, la suite des outils de référence). La bataille
# a son propre hasard à graine, séparé de celui de la campagne (hasard.gd), pour
# qu'une instance se rejoue seule ; la campagne tire la graine dans le sien.
static func hasard(b: Dictionary) -> float:
	if b.tirage >= 0.0:
		return b.tirage
	var a: int = (int(b.hasard) + 0x6D2B79F5) & 0xFFFFFFFF
	b.hasard = a
	var t := _imul(a ^ (a >> 15), 1 | a)
	t = ((t + _imul(t ^ (t >> 7), 61 | t)) & 0xFFFFFFFF) ^ t
	return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0

static func _imul(x: int, y: int) -> int:
	return (x * y) & 0xFFFFFFFF

# Un régiment entier, découpé en carrés ; rend leurs rangs dans b.carres.
# ang : null pour l'orientation du camp (-PI/2 = regarde le nord).
static func regiment(b: Dictionary, camp: int, type: String, x: float, y: float, ang = null) -> Array:
	var a: float = (-PI / 2.0 if camp == 0 else PI / 2.0) if ang == null else float(ang)
	var t0: Dictionary = Types.TYPES[type]
	var n := Types.nombre_carres(type)
	var places := Types.places(type)
	var c := cos(a)
	var s := sin(a)
	var reg: int = b.carres.size()
	var angles := 0
	var ids := []
	for k in n:
		var sx: float = places[k][0]
		var sr: float = places[k][1]
		var role := ""
		if t0.has("mixte"):
			role = "pike"
			if absf(sx) == 2.0 and angles < int(t0.mixte.angles):
				role = "shot"
			if absf(sx) == 2.0:
				angles += 1
		var back := sr * (SQ + 4.0)
		var u := _carre_neuf(b, camp, type, role, x + (-s) * sx * SQ * 1.04 + c * back, y + c * sx * SQ * 1.04 + s * back, a)
		u.reg = reg
		ids.append(u.id)
	for i in 30:
		separer(b)
	return ids

# Un seul carré, posé à la main (tests, renforts). role : "pike" ou "shot" pour le tercio.
static func carre_seul(b: Dictionary, camp: int, type: String, x: float, y: float, ang: float, role: String = "") -> Dictionary:
	if role == "" and Types.TYPES[type].has("mixte"):
		role = "pike"
	return _carre_neuf(b, camp, type, role, x, y, ang)

static func _carre_neuf(b: Dictionary, camp: int, type: String, role: String, x: float, y: float, a: float) -> Dictionary:
	var t := Types.carre(type, role)
	var u := {
		"id": b.carres.size(), "camp": camp, "type": type, "role": role, "tk": type + "/" + role, "reg": -1,
		"x": x, "y": y, "ang": a, "hommes": t.hommes_carre, "moral": t.moral, "prof": SQ,
		"ordre": null, "contacts": [], "contacts_avant": 0, "bouge": false, "a_bouge": false, "courait": false,
		"elan": 0.0, "elan_k": 1.0, "recharge": 0.0, "recharge_max": 0.0, "deroute": false, "fuite_t": 0.0,
		"rallie": false, "mort": false, "sorti": false, "sous_feu": 0.0, "v": 0.0, "av": 0.0, "av_t": null,
		"feu": "roul" if t.arme_a_feu else "", "pret": 1.0, "herisson": 0.0, "veut_h": false,
		"creuse": 0.0, "veut_creuser": false, "chantier": -1, "fort": -1,
		"carac": "", "veut_carac": t.caracole, "carac_cible": -1, "carac_s": 0.0, "carac_o": 0.0, "carac_x": null, "carac_retour": null,
		"a_cheval": t.dragons, "arret_t": 0.0, "remonte_t": 0.0, "fumee": 0.0, "fatigue": 0.0, "tenue": "",
		"tir_t": JAMAIS, "mouv_t": -99.0, "contacts_choc": 0, "vise": null, "cap_fuite": null, "fuite_droit": false,
		"soutien_t": null, "soutien": 0, "engages": -1.0,
	}
	b.carres.append(u)
	return u

static func T(u: Dictionary) -> Dictionary:
	var t = Types._cache.get(u.tk)
	return t if t != null else Types.carre(u.type, u.role)

# Multiplicateur venu de la campagne (bataille.gd : moral et fatigue de l'armée) :
# u.mod = {a: attaque en mêlée, d: défense, m: moral plein, s: vitesse} ; 1 sans lui
# (batailles d'essai). Comme l'ancien jeu (bloc 010), le tir n'en dépend pas.
static func md(u: Dictionary, k: String) -> float:
	var m = u.get("mod")
	return 1.0 if m == null else float(m.get(k, 1.0))

# ---------- géométrie ----------

static func ecart_angle(a: float, c: float) -> float:
	var d := fmod(a - c, PI * 2.0)
	if d > PI:
		d -= PI * 2.0
	if d < -PI:
		d += PI * 2.0
	return d

static func frac(u: Dictionary) -> float:
	return maxf(0.0, u.hommes / T(u).hommes_carre)

static func dist(a: Dictionary, c: Dictionary) -> float:
	return Vector2(c.x - a.x, c.y - a.y).length()

static func sur_colline(b: Dictionary, u: Dictionary) -> bool:
	for q in b.terrain.collines:
		if Vector2(u.x - q.x, u.y - q.y).length() < q.r * 0.8:
			return true
	return false

static func en_foret(b: Dictionary, u: Dictionary) -> bool:
	for f in b.terrain.forets:
		if Vector2(u.x - f.x, u.y - f.y).length() < f.r:
			return true
	return false

static func foret_amie(b: Dictionary, u: Dictionary) -> bool:
	return T(u).foret and en_foret(b, u)

static func face_a(d: Dictionary, x: float, y: float, lim: float = 1.0) -> bool:
	return absf(ecart_angle(atan2(y - d.y, x - d.x), d.ang)) < lim

static func peut_herisson(u: Dictionary) -> bool:
	return T(u).piques or T(u).mixte

static func cote(b: Dictionary, d: Dictionary, a: Dictionary) -> float:
	if d.herisson > 0.5:
		return 1.0
	var e := absf(ecart_angle(atan2(a.y - d.y, a.x - d.x), d.ang))
	return 1.0 if e < 1.0 else (1.6 if e < 2.25 else 2.3)

# Avancement du retranchement occupé (0 si le carré bouge).
static func fort_de(b: Dictionary, u: Dictionary) -> float:
	return b.forts[u.fort].b if u.fort >= 0 and not u.bouge else 0.0

# Abri du retranchement contre un coup venu de (x, y) : seulement de face.
static func abri(b: Dictionary, e: Dictionary, x: float, y: float, k: float = 0.55) -> float:
	var f := fort_de(b, e)
	return 1.0 - k * f if f > 0.0 and face_a(e, x, y, 1.25) else 1.0

# Deux carrés ne se superposent pas : ennemis, ils se repoussent au contact ;
# amis, seulement à l'arrêt et en douceur. Grille de 32 m, dans l'ordre de l'ancien jeu.
static func separer(b: Dictionary) -> void:
	var l := []
	for u in b.carres:
		if not u.mort and not u.deroute:
			l.append(u)
	if l.size() < 2:
		return
	var grille := {}
	for u in l:
		var k := Vector2i(floori(u.x / (SQ * 2.0)), floori(u.y / (SQ * 2.0)))
		if not grille.has(k):
			grille[k] = []
		grille[k].append(u)
	for u in l:
		var cx := floori(u.x / (SQ * 2.0))
		var cy := floori(u.y / (SQ * 2.0))
		for i in range(-1, 2):
			for j in range(-1, 2):
				var k := Vector2i(cx + i, cy + j)
				if not grille.has(k):
					continue
				for v in grille[k]:
					if v.id <= u.id:
						continue
					if u.camp != v.camp:
						_ecarter(u, v, -1.5, 1.0)
					elif not u.bouge and not v.bouge:
						_ecarter(u, v, -1.0, 0.6)

static func _ecarter(a: Dictionary, c: Dictionary, jeu: float, k: float) -> void:
	var dx: float = c.x - a.x
	var dy: float = c.y - a.y
	var h := SQ / 2.0
	if absf(dx) > SQ * 1.5 + jeu or absf(dy) > SQ * 1.5 + jeu:
		return
	var best := 1.0e9
	var bx := 0.0
	var by := 0.0
	for an in [a.ang, a.ang + 1.5708, c.ang, c.ang + 1.5708]:
		var ax := cos(an)
		var ay := sin(an)
		var d := dx * ax + dy * ay
		var ea := h * (absf(cos(an - a.ang)) + absf(sin(an - a.ang)))
		var eb := h * (absf(cos(an - c.ang)) + absf(sin(an - c.ang)))
		var ov := ea + eb + jeu - absf(d)
		if ov <= 0.0:
			return
		if ov < best:
			best = ov
			var sg := -1.0 if d < 0.0 else 1.0
			bx = ax * sg
			by = ay * sg
	var wa := (0.3 if not a.contacts.is_empty() else 1.0) * (1.0 if a.bouge else 0.6)
	var wb := (0.3 if not c.contacts.is_empty() else 1.0) * (1.0 if c.bouge else 0.6)
	var t := wa + wb
	if t == 0.0:
		t = 1.0
	t /= k
	a.x -= bx * best * wa / t
	a.y -= by * best * wa / t
	c.x += bx * best * wb / t
	c.y += by * best * wb / t

# ---------- pertes et moral (section 2) ----------

static func _soutien(b: Dictionary, u: Dictionary) -> int:
	if u.soutien_t != null and b.temps - u.soutien_t < 0.5:
		return u.soutien
	var n := 0
	var r := SQ * 1.9
	for o in b.carres:
		if o.id == u.id or o.camp != u.camp or o.mort or o.deroute:
			continue
		if absf(o.x - u.x) > r or absf(o.y - u.y) > r:
			continue
		if dist(o, u) < r:
			n += 1
			if n >= 2:
				break
	u.soutien_t = b.temps
	u.soutien = n
	return n

static func k_cohesion(b: Dictionary, e: Dictionary) -> float:
	var k := clampf(1.5 - T(e).cohesion / 100.0, 0.6, 1.2)
	if _soutien(b, e) >= 2:
		k *= 0.9
	return k

static func k_defense(e: Dictionary) -> float:
	var k: float = (1.0 - 0.2 * e.fatigue) * md(e, "d")
	if T(e).doctrine == "defense" and e.contacts.size() > 0 and not e.bouge and not e.deroute:
		k *= 1.15
	return k

# Retire X hommes d'origine au carré e, avec tous les multiplicateurs, dans
# l'ordre de l'ancien jeu. Le contexte (corps à corps, trait) est dans b._mel et b._proj.
static func pertes(b: Dictionary, e: Dictionary, x: float) -> void:
	if e.mort:
		return
	var t := T(e)
	if x > 0.0 and t.ps and e.deroute:
		x *= FUITE
	if x > 0.0 and b.terrain.has("relief"):
		x *= Champ.k_pertes(b, e)
	if x > 0.0:
		if b._mel >= 0 and b._mel != e.id and b.carres[b._mel].camp != e.camp:
			x *= k_melee(b, b.carres[b._mel], e)
		elif b._proj != null and b._proj.cible == e.id:
			x *= (0.55 if foret_amie(b, e) else 1.0) * abri(b, e, b._proj.x0, b._proj.y0)
	if e.deroute or not (x > 0.0):
		_pertes_base(b, e, x)
		return
	var m0: float = e.moral
	_pertes_base(b, e, x / k_defense(e))
	if not e.mort and not e.deroute:
		var d: float = m0 - e.moral
		if d > 0.0:
			e.moral = m0 - d * k_cohesion(b, e)
			if e.moral <= 0.0:
				deroute(b, e)

static func _pertes_base(b: Dictionary, e: Dictionary, x: float) -> void:
	var t := T(e)
	x *= t.k
	if b._mel >= 0:
		x *= TENUE_ATT.get(b.carres[b._mel].tenue, 1.0) * TENUE_DEF.get(e.tenue, 1.0)
	x /= t.n
	if e.mort:
		return
	e.hommes -= x
	e.moral -= x / t.hommes_carre * 100.0 * MOR
	if e.hommes <= 0.0:
		e.hommes = 0.0
		e.mort = true
		return
	if not e.deroute and (e.moral <= 0.0 or frac(e) < 0.15):
		deroute(b, e)

# Le carré part en déroute ; ses voisins à moins de 190 m perdent 0,8 de moral.
static func deroute(b: Dictionary, u: Dictionary) -> void:
	var pres := []
	for o in b.carres:
		if o.id != u.id and o.camp == u.camp and not o.mort and not o.deroute and dist(o, u) < 190.0:
			pres.append(o)
	u.deroute = true
	u.fuite_t = 0.0
	u.ordre = null
	u.moral = 0.0
	for o in pres:
		o.moral -= 8.0
	for o in pres:
		if not o.deroute:
			o.moral += 8.0 * (1.0 - 1.0 / 10.0)
	if u.has("leg"):
		_legende_plie(b, u)

# Un régiment légendaire qui plie ébranle ses voisins (bloc 019) : −6 de moral
# partagé entre ses carrés, à 260 m ; annonce quand la moitié de ses carrés a plié.
static func _legende_plie(b: Dictionary, u: Dictionary) -> void:
	var siens: Array = b.carres.filter(func(o): return o.reg == u.reg)
	var k := 1.0 / maxf(1.0, siens.size())
	for o in b.carres:
		if o.reg != u.reg and o.camp == u.camp and not o.mort and not o.deroute and dist(o, u) < 260.0:
			o.moral -= 6.0 * k
	var plies: int = siens.filter(func(o): return o.deroute or o.mort).size()
	if plies * 2 >= siens.size() and not u.leg.get("plie", false):
		for o in siens:
			o.leg["plie"] = true
		Champ.annoncer(b, "legende", u.camp, String(u.leg.n))

static func choc_moral(b: Dictionary, e: Dictionary, m: float) -> void:
	if e.mort or e.deroute or not (m > 0.0):
		return
	e.moral -= m
	if e.moral <= 0.0:
		deroute(b, e)

# ---------- corps à corps (section 3) ----------

static func k_melee(b: Dictionary, a: Dictionary, e: Dictionary) -> float:
	var k := 1.0
	var ta := T(a)
	var te := T(e)
	if ta.cavalerie and peut_herisson(e):
		var h: float = e.herisson
		if te.piques or h > 0.0:
			k *= (0.5 if te.piques and face_a(e, a.x, a.y) else 1.0) * (1.0 - h) + 0.3 * h
	if ta.piques and te.cavalerie:
		k *= (1.6 if face_a(a, e.x, e.y) else 1.0) * (1.0 + 1.4 * a.herisson)
	if ta.cavalerie and te.dragons and not e.a_cheval and face_a(e, a.x, a.y):
		k *= 0.7
	k *= abri(b, e, a.x, a.y, 0.3)
	if foret_amie(b, a):
		k *= 1.35
	if foret_amie(b, e):
		k *= 0.75
	return k

# La cavalerie qui charge des piques de face, un hérisson ou un retranchement perd son élan.
static func _brise(b: Dictionary, u: Dictionary, e: Dictionary) -> bool:
	if e.mort:
		return false
	var fr := face_a(e, u.x, u.y)
	return T(u).cavalerie and (e.herisson > 0.5 or T(e).piques and fr) or fort_de(b, e) > 0.5 and fr

# dt secondes de corps à corps du carré u contre tous ses contacts.
static func melee(b: Dictionary, u: Dictionary, dt: float) -> void:
	if u.contacts.is_empty() or u.deroute:
		return
	var t := T(u)
	if u.elan > 0.0:
		for i in u.contacts:
			if _brise(b, u, b.carres[i]):
				u.elan = 0.0
				break
	if t.cavalerie:
		for i in u.contacts:
			var e: Dictionary = b.carres[i]
			if e.mort or not peut_herisson(e):
				continue
			var h: float = e.herisson
			if h > 0.0 or T(e).piques and face_a(e, u.x, u.y):
				u.moral -= (1.2 + 3.5 * h) * dt
	if u.moral <= 0.0 and not u.deroute:
		deroute(b, u)
		return
	var avant: int = b._mel
	b._mel = u.id
	var att: float = (t.attaque * (1.0 - 0.3 * u.fatigue) if u.fatigue != 0.0 else t.attaque) * md(u, "a")
	var n: int = u.contacts.size()
	var charge: float = u.elan_k if u.elan > 0.0 else 1.0
	for i in u.contacts:
		var e: Dictionary = b.carres[i]
		if e.mort:
			continue
		var fm := cote(b, e, u)
		var te := T(e)
		var x := att * CAS * sqrt(frac(u)) * charge / n * fm * (2.2 if e.deroute else 1.0) * (1.1 if sur_colline(b, u) else 1.0)
		if t.genre == "cav" and te.genre == "inf" and fm == 1.0 and not e.deroute:
			x *= 0.5
		pertes(b, e, x * dt / (te.defense * (1.25 if sur_colline(b, e) else 1.0)) / te.robustesse)
		if not e.mort and not e.deroute:
			if fm > 1.0:
				e.moral -= (fm - 1.0) * 2.5 * dt
			if u.elan > 0.0:
				e.moral -= (u.elan_k - 1.0) * 3.0 * dt
			if e.moral <= 0.0:
				deroute(b, e)
	b._mel = avant

# ---------- fumée ----------

static func ajouter_fumee(b: Dictionary, x: float, y: float, r: float, a: float, vie: float) -> void:
	b["_fg"] = null
	var f: Array = b.fumee
	var n := 0
	var i := f.size() - 1
	while i >= 0 and n < 40:
		var c: Dictionary = f[i]
		if c.t < c.vie * 0.3 and absf(c.x - x) < c.r * 0.6 and absf(c.y - y) < c.r * 0.6:
			c.a = minf(1.0, c.a + a * 0.5)
			c.r = maxf(c.r, r)
			c.vie = maxf(c.vie, c.t + vie * 0.8)
			return
		i -= 1
		n += 1
	f.append({"x": x, "y": y, "r": r, "a": minf(1.0, a), "t": 0.0, "vie": vie, "r0": r})
	if f.size() > FUMEE_MAX:
		b.fumee = f.slice(f.size() - FUMEE_MAX)

# Densité de fumée en un point (0 à 1). Les nuages sont rangés dans une grille
# de 50 m, refaite quand la fumée change (b._fg, jamais sauvegardée).
static func fumee_en(b: Dictionary, x: float, y: float) -> float:
	if b.fumee.is_empty():
		return 0.0
	var g = b.get("_fg")
	if g == null:
		g = {}
		for c in b.fumee:
			for i in range(floori((c.x - c.r) / 50.0), floori((c.x + c.r) / 50.0) + 1):
				for j in range(floori((c.y - c.r) / 50.0), floori((c.y + c.r) / 50.0) + 1):
					var k := Vector2i(i, j)
					if not g.has(k):
						g[k] = []
					g[k].append(c)
		b["_fg"] = g
	var l = g.get(Vector2i(floori(x / 50.0), floori(y / 50.0)))
	if l == null:
		return 0.0
	var s := 0.0
	for c in l:
		var dx: float = x - c.x
		var dy: float = y - c.y
		var q: float = (dx * dx + dy * dy) / (c.r * c.r)
		if q < 1.0:
			s += c.a * (1.0 - q)
	return minf(1.0, s)

# Ligne de tir de a vers e : un carré ami dessus bloque ; fumée moyenne le long.
static func ligne(b: Dictionary, a: Dictionary, e: Dictionary) -> Dictionary:
	var dx: float = e.x - a.x
	var dy: float = e.y - a.y
	var l := Vector2(dx, dy).length()
	if l == 0.0:
		l = 1.0
	var ux := dx / l
	var uy := dy / l
	var m0: float = a.prof / 2.0 + 2.0
	var m1: float = l - e.prof / 2.0 - 2.0
	var ami = null
	for f in b.carres:
		if f.id == a.id or f.camp != a.camp or f.mort or f.deroute:
			continue
		var rx: float = f.x - a.x
		var ry: float = f.y - a.y
		var al := rx * ux + ry * uy
		if al < m0 or al > m1:
			continue
		if absf(ry * ux - rx * uy) < SQ * 0.5 + 1.0:
			ami = f
			break
	var sm := 0.0
	var n := maxi(2, mini(8, roundi(l / 30.0)))
	if not b.fumee.is_empty():
		for i in range(1, n):
			sm += fumee_en(b, a.x + dx * i / n, a.y + dy * i / n)
		sm = minf(1.0, sm / (n - 1) * 1.6)
	return {"ok": ami == null, "fumee": sm, "ami": ami}

# ---------- tir (sections 4 et 5) ----------

static func _cache(b: Dictionary, e: Dictionary, d: float) -> bool:
	return foret_amie(b, e) and e.contacts.is_empty() and not (b.temps - e.tir_t < 3.0) and d > 90.0

static func choisir_cible(b: Dictionary, u: Dictionary, r: Dictionary):
	var t := T(u)
	var arc := 9.0 if t.genre == "skirm" or t.cavalerie else (0.45 if t.genre == "art" else 1.2)
	var o = u.ordre
	var liste := []
	var cote_a = null
	var cote_d := 0.0
	for e in b.carres:
		if e.camp == u.camp or e.mort:
			continue
		var d := dist(u, e) - SQ / 3.0
		if d > r.portee or _cache(b, e, d) or not Champ.vu(b, e):
			continue
		var melee_amie := false
		for i in e.contacts:
			if b.carres[i].camp == u.camp:
				melee_amie = true
				break
		if melee_amie:
			continue
		var a := atan2(e.y - u.y, e.x - u.x)
		if arc < 9.0 and absf(ecart_angle(a, u.ang)) > arc:
			if cote_a == null or d < cote_d:
				cote_a = a
				cote_d = d
			continue
		var sc: float = maxf(1.0, d) * (1.0 + e.fumee * 0.8) * (1.6 if e.deroute else 1.0)
		if o != null and o.type == "attaque" and o.cible == e.id:
			sc *= 0.3
		liste.append([sc, liste.size(), e, maxf(0.0, d)])
	u.vise = cote_a if cote_a != null and liste.is_empty() else null
	liste.sort_custom(func(p, q): return p[0] < q[0] or p[0] == q[0] and p[1] < q[1])
	var colline: bool = t.genre == "art" and sur_colline(b, u)
	for i in mini(4, liste.size()):
		var e: Dictionary = liste[i][2]
		var l := ligne(b, u, e)
		if l.ok or colline and not sur_colline(b, l.ami):
			return {"e": e, "d": liste[i][3], "l": l}
	return null

# Le carré u tire s'il est prêt (rechargement, cible, ligne libre).
static func tirer(b: Dictionary, u: Dictionary, dt: float) -> void:
	var t := T(u)
	var r = t.tir
	if r == null or u.deroute or not u.contacts.is_empty():
		return
	if not t.arme_a_feu:
		_tirer_arc(b, u, r, dt)
		return
	u.recharge -= dt
	if u.recharge > 0.0:
		return
	u.pret = 1.0
	if u.feu == "hold":
		u.recharge = 0.0
		return
	if t.dragons and u.a_cheval:
		return
	if t.genre == "art" and (u.bouge or b.temps - u.mouv_t < 3.0):
		return
	if t.genre == "inf" and u.bouge:
		return
	if t.cavalerie and not t.dragons and u.veut_carac and u.carac != "" and u.carac != "tir":
		return
	if u.herisson > 0.5 and not t.piques and t.mixte:
		return
	var c = choisir_cible(b, u, r)
	if c == null:
		u.recharge = 0.5
		return
	u.tir_t = b.temps
	if r.get("boulet", false):
		if c.d < r.mitraille.portee:
			_mitraille(b, u, r, c)
		else:
			_boulet(b, u, r, c)
	else:
		_balle(b, u, r, c)

static func _bouche(u: Dictionary) -> Vector2:
	var o: float = u.prof / 2.0 + 3.0
	return Vector2(u.x + cos(u.ang) * o, u.y + sin(u.ang) * o)

static func _balle(b: Dictionary, u: Dictionary, r: Dictionary, c: Dictionary) -> void:
	var e: Dictionary = c.e
	var pist: bool = r.arme == "pistolet"
	var rk := maxi(1, int(r.rangs))
	var salve: bool = pist or rk == 1 or u.feu == "salve"
	var part := 1.0 if salve else 1.0 / rk
	var q := clampf(c.d / r.portee, 0.0, 1.0)
	if salve:
		u.recharge_max = r.recharge * (1.0 if pist or rk == 1 else 1.5) * (0.9 + 0.2 * hasard(b))
		u.pret = 0.0
	else:
		u.recharge_max = r.recharge / rk * (0.85 + 0.3 * hasard(b))
	u.recharge = u.recharge_max
	var fum: float = c.l.fumee
	var acc := (1.3 - 1.05 * q) * (1.0 - 0.55 * fum) * (1.15 if salve and not pist else 1.0)
	if u.bouge:
		acc *= 0.6
	var te := T(e)
	if te.genre == "skirm":
		acc *= 0.65
	elif te.cavalerie:
		acc *= 1.1
	var dg: float = r.degats * 6.0 * sqrt(frac(u)) * part * acc
	if T(u).dragons:
		dg *= 0.75
	var sh := (14.0 if salve and not pist else (2.5 if pist else 0.6)) * (1.6 - 1.2 * q) * sqrt(frac(u)) * (1.0 - 0.4 * fum)
	var m := _bouche(u)
	var nn := 2 if salve and not pist else 1
	var px := -sin(u.ang)
	var py := cos(u.ang)
	for i in nn:
		var o := ((i - 0.5) * 0.5 if nn > 1 else 0.0) * SQ
		ajouter_fumee(b, m.x + px * o, m.y + py * o, 14.0 if salve and not pist else 9.0, 0.75 if salve and not pist else (0.3 if pist else 0.35), 22.0 + hasard(b) * 14.0)
	hasard(b)
	hasard(b)
	b.projectiles.append({"genre": "pistolet" if pist else "balle", "x0": m.x, "y0": m.y, "t": 0.0, "duree": 0.05 + c.d / 1100.0,
		"cible": e.id, "src": u.id, "salve": salve, "degats": dg, "choc": sh})
	hasard(b)

static func _boulet(b: Dictionary, u: Dictionary, r: Dictionary, c: Dictionary) -> void:
	var e: Dictionary = c.e
	var d: float = c.d + SQ / 3.0
	var a: float = atan2(e.y - u.y, e.x - u.x) + (hasard(b) - 0.5) * 0.035 * (1.0 + c.l.fumee)
	var m := _bouche(u)
	var chute := maxf(30.0, d + (hasard(b) - 0.5) * 24.0)
	var course := minf(r.portee * 1.15, chute + 150.0)
	var rebonds := 0
	for x in [chute, chute + 65.0, chute + 120.0]:
		if x < course:
			rebonds += 1
	u.recharge_max = r.recharge * (0.9 + 0.2 * hasard(b))
	u.recharge = u.recharge_max
	ajouter_fumee(b, m.x + cos(a) * 6.0, m.y + sin(a) * 6.0, 22.0, 0.85, 30.0 + hasard(b) * 10.0)
	b.projectiles.append({"genre": "boulet", "x0": m.x, "y0": m.y, "ang": a, "course": course, "chute": chute, "rebonds": rebonds,
		"t": 0.0, "duree": 0.12 + chute / 450.0, "cible": e.id, "src": u.id, "degats": r.degats, "touches": 0})
	hasard(b)

static func _mitraille(b: Dictionary, u: Dictionary, r: Dictionary, c: Dictionary) -> void:
	var e: Dictionary = c.e
	var a := atan2(e.y - u.y, e.x - u.x)
	var m := _bouche(u)
	u.recharge_max = r.recharge * 0.8 * (0.9 + 0.2 * hasard(b))
	u.recharge = u.recharge_max
	ajouter_fumee(b, m.x + cos(a) * 8.0, m.y + sin(a) * 8.0, 24.0, 0.9, 28.0 + hasard(b) * 10.0)
	b.projectiles.append({"genre": "mitraille", "x0": m.x, "y0": m.y, "ang": a, "portee": r.mitraille.portee * 1.05,
		"t": 0.0, "duree": 0.08 + c.d / 900.0, "cible": e.id, "src": u.id, "degats": r.mitraille.degats, "touches": 0})
	hasard(b)

# L'arc des guerriers amérindiens : l'ancienne règle des traits.
static func _tirer_arc(b: Dictionary, u: Dictionary, r: Dictionary, dt: float) -> void:
	u.recharge -= dt
	if u.recharge > 0.0:
		return
	var cible = null
	var o = u.ordre
	if o != null and o.type == "attaque" and not b.carres[o.cible].mort and dist(b.carres[o.cible], u) < r.portee:
		cible = b.carres[o.cible]
	if cible == null:
		var bd: float = r.portee
		for e in b.carres:
			if e.camp == u.camp or e.mort:
				continue
			var d := dist(e, u) - SQ / 3.0
			if d < bd:
				bd = d
				cible = e
	if cible == null:
		return
	u.recharge = r.recharge * (0.85 + hasard(b) * 0.3)
	var d := dist(cible, u)
	hasard(b)
	hasard(b)
	b.projectiles.append({"genre": "trait", "x0": u.x, "y0": u.y, "t": 0.0, "duree": 0.35 + d / 500.0, "cible": cible.id, "src": u.id,
		"degats": r.degats * 2.0 * sqrt(frac(u))})
	hasard(b)
	u.tir_t = b.temps

# Le projectile p arrive.
static func impact(b: Dictionary, p: Dictionary) -> void:
	match p.genre:
		"boulet":
			_impact_boulet(b, p)
		"mitraille":
			_impact_mitraille(b, p)
		"trait":
			_impact_trait(b, p)
		_:
			_impact_balle(b, p)

static func _impact_balle(b: Dictionary, p: Dictionary) -> void:
	var e: Dictionary = b.carres[p.cible]
	if e.mort:
		return
	e.sous_feu = 1.5
	var te := T(e)
	var x: float = p.degats / te.defense * (0.85 if sur_colline(b, e) else 1.0) / sqrt(te.robustesse) * abri(b, e, p.x0, p.y0) \
		* (0.55 if foret_amie(b, e) else 1.0) * (1.0 + 0.3 * e.herisson)
	pertes(b, e, x)
	choc_moral(b, e, p.choc * abri(b, e, p.x0, p.y0, 0.4) * (1.15 if te.cavalerie else 1.0) * (0.6 if foret_amie(b, e) else 1.0))

static func _profondeur(e: Dictionary) -> float:
	var t := T(e)
	var g: String = t.genre
	var d := 0.4 if g == "skirm" else (0.7 if g == "lcav" else (0.9 if g == "cav" else (0.5 if g == "art" else (1.35 if t.piques else 1.0))))
	d *= clampf(e.prof / SQ, 0.6, 1.8)
	return d * (1.0 + 0.9 * e.herisson)

static func _impact_boulet(b: Dictionary, p: Dictionary) -> void:
	var src: Dictionary = b.carres[p.src]
	var c := cos(p.ang)
	var sn := sin(p.ang)
	var d: float = p.chute
	var fin: float = p.course
	var zones := [[d * 0.35, d + 12.0], [d + 50.0, d + 85.0], [d + 110.0, fin]]
	var liste := []
	for e in b.carres:
		if e.mort or e.camp == src.camp:
			continue
		var rx: float = e.x - p.x0
		var ry: float = e.y - p.y0
		var al := rx * c + ry * sn
		if al < 0.0 or al > fin:
			continue
		if absf(ry * c - rx * sn) < SQ / 2.0 + 1.5:
			for z in zones:
				if al >= z[0] and al <= z[1]:
					liste.append([al, liste.size(), e])
					break
	liste.sort_custom(func(m, n): return m[0] < n[0] or m[0] == n[0] and m[1] < n[1])
	var en := 1.0
	for l in liste:
		if en < 0.15:
			break
		var e: Dictionary = l[2]
		var x: float = p.degats * 1.1 * en * _profondeur(e) * abri(b, e, p.x0, p.y0, 0.5) * (0.6 if foret_amie(b, e) else 1.0)
		e.sous_feu = 1.5
		pertes(b, e, x)
		p.touches += 1
		choc_moral(b, e, 3.0 * en * abri(b, e, p.x0, p.y0, 0.4))
		en *= 0.72

static func _impact_mitraille(b: Dictionary, p: Dictionary) -> void:
	var src: Dictionary = b.carres[p.src]
	for e in b.carres:
		if e.mort or e.camp == src.camp:
			continue
		var dx: float = e.x - p.x0
		var dy: float = e.y - p.y0
		var d := Vector2(dx, dy).length()
		if d > p.portee + SQ / 2.0:
			continue
		if absf(ecart_angle(atan2(dy, dx), p.ang)) > 0.12 + atan2(SQ / 2.0, maxf(1.0, d)):
			continue
		var te := T(e)
		var f := maxf(0.15, 1.0 - 0.65 * d / p.portee)
		var k := 0.6 if te.genre == "skirm" else (1.1 if te.cavalerie else 1.0)
		var x: float = p.degats * 1.5 * f * k * abri(b, e, p.x0, p.y0, 0.45) * (0.6 if foret_amie(b, e) else 1.0) * (1.0 + 0.3 * e.herisson)
		e.sous_feu = 1.5
		pertes(b, e, x)
		p.touches += 1
		choc_moral(b, e, 5.0 * f * abri(b, e, p.x0, p.y0, 0.4))

static func _impact_trait(b: Dictionary, p: Dictionary) -> void:
	var e: Dictionary = b.carres[p.cible]
	var m0: float = e.moral
	if not e.mort:
		b._proj = p
		var te := T(e)
		var x: float = p.degats * 0.5 / te.defense * (0.8 if sur_colline(b, e) else 1.0)
		if te.genre == "skirm":
			x *= 0.7
		e.sous_feu = 1.5
		pertes(b, e, x)
		b._proj = null
		if not e.mort and not e.deroute:
			e.moral -= 0.35
			if e.moral <= 0.0:
				deroute(b, e)
	var s: Dictionary = b.carres[p.src]
	var ts := T(s)
	if not e.mort and not e.deroute and m0 > e.moral and ts.doctrine == "mobilite" and (ts.genre == "lcav" or ts.genre == "skirm"):
		e.moral -= 0.3
		if e.moral <= 0.0:
			deroute(b, e)

# ---------- ordres propres à l'époque (section 6) ----------

static func fixer_feu(b: Dictionary, u: Dictionary, mode: String) -> bool:
	var t := T(u)
	if not t.arme_a_feu or not mode in ["roul", "salve", "hold"]:
		return false
	var r: Dictionary = t.tir
	if mode == "salve" and u.feu == "roul" and b.temps - u.tir_t < r.recharge and int(r.rangs) > 1:
		u.recharge_max = r.recharge * 0.6
		u.recharge = maxf(u.recharge, u.recharge_max)
	u.feu = mode
	return true

static func fixer_herisson(u: Dictionary, oui: bool) -> bool:
	if not peut_herisson(u) or u.mort:
		return false
	u.veut_h = oui
	if oui:
		u.ordre = null
		u.veut_creuser = false
	return true

static func peut_creuser(u: Dictionary) -> bool:
	return T(u).genre in ["inf", "art", "skirm"]

static func creuser(u: Dictionary) -> bool:
	if u.mort or u.deroute or not peut_creuser(u):
		return false
	u.veut_creuser = true
	u.ordre = null
	return true
