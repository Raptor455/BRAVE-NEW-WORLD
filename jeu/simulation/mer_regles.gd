extends RefCounted

# Règles pures de la mer (fil MER, temps 1) : vents dominants, courants, allure des
# flottes, prévision de traversée, vivres et eau au large, coups de mer, convois,
# course et blocus. Fonctions statiques sans état ni hasard propre : le tirage est
# fourni par l'appelant (monde.hasard au temps 2). Cahier : docs/regles/mer.md.
# Références : tests/references/mer.json (node outils/regles/mer.cjs).
#
# Positions en km de carte, comme Carte.km ; vecteurs (cap, vent, courant) dans le
# même repère, x vers l'est de la carte, y vers le bas (le sud).
# Les types de navires sont un dictionnaire clé -> {sp, cap, up, war, role} : la table SHIP
# de l'ancien jeu (références, règle « types ») ; au temps 2, le fichier de données des navires.

const Carte = preload("res://simulation/carte.gd")

const ALLURE_LARGE := 135.0   # km par jour au large, vent de travers (NAVH.v)
const EAU := 8                # jours d'eau douce sans toucher la côte (MAXW)
const CALE := 100             # jours de réserve de traversée au large (NAVH.soute)
const VIVRES := 20            # jours de vivres des équipages (FL.food)
const PAS_ROUTE := 18.0       # km entre deux points de calcul d'une traversée

# Vents dominants (vecteurs géographiques : u vers l'est, v vers le nord, là où le vent pousse).
const ALIZE_N := [-0.87, -0.5]
const OUEST_N := [0.95, 0.31]
const POLAIRE := [-0.95, -0.31]
const ALIZE_S := [-0.87, 0.5]
const OUEST_S := [1.0, 0.0]
const POLAIRE_ALLURE := [-0.4, -0.26, -0.1, 0.06, 0.22]   # vent debout … vent arrière
# Courants : largeur en km, points [lon, lat, force] (Gulf Stream, Canaries, équatorial
# nord, Labrador, équatorial sud, Brésil).
const COURANTS := [
	{"l": 130.0, "p": [[-86, 22, .3], [-82.5, 23.4, .4], [-80, 25, .45], [-79.8, 27.5, .45], [-79.5, 30, .4], [-76.5, 33.5, .35],
		[-74.5, 36, .3], [-70, 38.3, .25], [-62, 40, .2], [-50, 42, .15], [-40, 45, .12], [-28, 48, .1], [-15, 51, .08]]},
	{"l": 220.0, "p": [[-10, 42, .15], [-11, 36, .2], [-14, 30, .2], [-18, 24, .2], [-22, 17, .15]]},
	{"l": 300.0, "p": [[-20, 15, .12], [-40, 14, .15], [-60, 14, .15], [-75, 16, .1]]},
	{"l": 160.0, "p": [[-62, 61, .15], [-56, 55, .2], [-52, 49, .2], [-50, 44, .1]]},
	{"l": 300.0, "p": [[2, -2, .12], [-20, -4, .18], [-34, -6, .15]]},
	{"l": 200.0, "p": [[-35, -9, .1], [-38, -15, .15], [-41, -22, .15], [-46, -28, .1]]},
]
static var _segments: Array = []   # courants projetés, calculés une fois

# ---- Calendrier de l'ancien jeu (mois de 30 jours, jour 0 = 1er mars 1607) ----

static func mois_du_jour(jour: float) -> int:
	return (int(floor(maxf(0.0, jour) / 30.0)) + 2) % 12

# Hiver × 0,85, automne × 0,93 (mois 0 = janvier).
static func multiplicateur_saison(mois: int) -> float:
	if mois >= 8 and mois <= 10:
		return 0.93
	if mois >= 2 and mois <= 7:
		return 1.0
	return 0.85

# ---- Vents, courants, mauvais temps ----

static func _lisse(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

# Vent dominant en (lon, lat) au mois m (12 = moyenne de l'année) : [u, v, force, zone].
static func vent(lon: float, lat: float, m: int) -> Array:
	var an := 0.0 if m > 11 else cos((m - 6.5) * PI / 6.0)
	var zc := 4.0 + 4.0 * an
	var hiv := -an
	var r := {"u": 0.0, "v": 0.0, "s": 0.08}
	var z := "calmes"
	var melange := func(a: Array, sa: float, b: Array, sb: float, t: float) -> void:
		t = _lisse(t)
		r.u = a[0] + (b[0] - a[0]) * t
		r.v = a[1] + (b[1] - a[1]) * t
		r.s = sa + (sb - sa) * t
	if lat >= zc:
		var y := lat - zc
		var b1 := 27.0 + 3.0 * an
		var sw := 0.8 + 0.17 * hiv
		if y < 6:
			melange.call([0.0, 0.0], 0.08, ALIZE_N, 0.8, (y - 2.5) / 3.5)
			z = "calmes" if y < 3.5 else "alizés"
		elif lat < b1:
			r = {"u": ALIZE_N[0], "v": ALIZE_N[1], "s": 0.8}
			z = "alizés"
		elif lat < b1 + 10:
			var t := (lat - b1) / 10.0
			melange.call(ALIZE_N, 0.8, OUEST_N, sw, t)
			r.s *= 1.0 - 0.55 * sin(PI * t)
			z = "latitudes des chevaux"
		elif lat < 62:
			r = {"u": OUEST_N[0], "v": OUEST_N[1], "s": sw}
			z = "vents d'ouest"
		else:
			melange.call(OUEST_N, sw, POLAIRE, 0.55, (lat - 62.0) / 4.0)
			z = "vents d'ouest" if lat < 64 else "vents polaires"
		# Alizé portugais : l'été, le vent du nord descend la côte ibérique vers les Canaries.
		if m >= 4 and m <= 8 and lon > -22 and lon < -5 and lat > 28 and lat < 44:
			var t := minf(1.0, minf(minf((lon + 22.0) / 6.0, (-5.0 - lon) / 4.0), minf((lat - 28.0) / 4.0, (44.0 - lat) / 4.0))) * 0.7
			r.u += (-0.3 - r.u) * t
			r.v += (-0.95 - r.v) * t
			r.s += (0.65 - r.s) * t
	else:
		var y := zc - lat
		var ls := -lat
		var b1 := 27.0 - 3.0 * an
		var sw := 0.85 - 0.17 * hiv
		if y < 5:
			melange.call([0.0, 0.0], 0.08, ALIZE_S, 0.8, (y - 2.0) / 3.0)
			z = "calmes" if y < 3 else "alizés"
		elif ls < b1:
			r = {"u": ALIZE_S[0], "v": ALIZE_S[1], "s": 0.8}
			z = "alizés"
		elif ls < b1 + 10:
			var t := (ls - b1) / 10.0
			melange.call(ALIZE_S, 0.8, OUEST_S, sw, t)
			r.s *= 1.0 - 0.55 * sin(PI * t)
			z = "latitudes des chevaux"
		else:
			r = {"u": OUEST_S[0], "v": OUEST_S[1], "s": sw}
			z = "vents d'ouest"
	var n := sqrt(r.u * r.u + r.v * r.v)
	if n > 1e-6:
		return [r.u / n, r.v / n, r.s, z]
	return [0.0, 0.0, r.s, z]

static func ouragan(lon: float, lat: float, m: int) -> bool:
	return m >= 7 and m <= 9 and lon > -98 and lon < -55 and lat > 10 and lat < 35

static func tempete_hiver(lon: float, lat: float, m: int) -> bool:
	return (m >= 10 or m <= 1) and lat > 40 and lat < 66 and lon > -72 and lon < -2

# Facteur de vitesse d'un voilier carré : vent arrière rapide, près serré lent, calmes ; courant.
static func allure(wx: float, wy: float, s: float, cx: float, cy: float, hx: float, hy: float) -> float:
	var t := (clampf(wx * hx + wy * hy, -1.0, 1.0) + 1.0) * 2.0
	var i := mini(3, int(t))
	var g: float = POLAIRE_ALLURE[i] + (POLAIRE_ALLURE[i + 1] - POLAIRE_ALLURE[i]) * (t - i)
	var calme := 0.42 + 0.58 * s / 0.5 if s < 0.5 else 1.0
	return maxf(0.25, calme * (1.0 + g * s / 0.8) + cx * hx + cy * hy)

# Courant au point (km de carte) : [cx, cy].
static func courant(x: float, y: float) -> Array:
	if _segments.is_empty():
		for c in COURANTS:
			var pts := []
			for p in c.p:
				var k := Carte.km(p[0], p[1])
				pts.append([k[0], k[1], float(p[2])])
			for q in range(1, pts.size()):
				_segments.append([pts[q - 1], pts[q], c.l])
	var cx := 0.0
	var cy := 0.0
	for sg in _segments:
		var a: Array = sg[0]
		var b: Array = sg[1]
		var vx: float = b[0] - a[0]
		var vy: float = b[1] - a[1]
		var l2 := vx * vx + vy * vy
		if l2 == 0.0:
			l2 = 1.0
		var t: float = ((x - a[0]) * vx + (y - a[1]) * vy) / l2
		if t < 0 or t > 1:
			continue
		var dd := Vector2(x - (a[0] + vx * t), y - (a[1] + vy * t)).length()
		if dd > sg[2]:
			continue
		var f: float = (a[2] + (b[2] - a[2]) * t) * (1.0 - dd / sg[2])
		var l := sqrt(l2)
		cx += vx / l * f
		cy += vy / l * f
	return [cx, cy]

# Vent au point dans le repère de la carte : [wx, wy, force, zone, lon, lat].
static func vent_carte(x: float, y: float, m: int) -> Array:
	var ll := Carte.lon_lat(x, y)
	var e0 := Carte.km(ll[0] - 0.25, ll[1])
	var e1 := Carte.km(ll[0] + 0.25, ll[1])
	var n0 := Carte.km(ll[0], ll[1] - 0.25)
	var n1 := Carte.km(ll[0], ll[1] + 0.25)
	var ex := _unitaire(e1[0] - e0[0], e1[1] - e0[1])
	var ny := _unitaire(n1[0] - n0[0], n1[1] - n0[1])
	var w := vent(ll[0], ll[1], m)
	return [w[0] * ex[0] + w[1] * ny[0], w[0] * ex[1] + w[1] * ny[1], w[2], w[3], ll[0], ll[1]]

static func _unitaire(dx: float, dy: float) -> Array:
	var d := sqrt(dx * dx + dy * dy)
	if d == 0.0:
		d = 1.0
	return [dx / d, dy / d]

# Multiplicateur de vitesse au point pour le cap (hx, hy) : vent et courant, amortis
# près des côtes, ralentis dans les zones d'ouragan et de tempête d'hiver.
static func multiplicateur(x: float, y: float, hx: float, hy: float, m: int, cote: bool) -> float:
	var w := vent_carte(x, y, m)
	var c := courant(x, y)
	var f := allure(w[0], w[1], w[2], c[0], c[1], hx, hy)
	if cote:
		f = 1.0 + (f - 1.0) * 0.6
	if m < 12 and ouragan(w[4], w[5], m):
		f *= 0.8
	if m < 12 and tempete_hiver(w[4], w[5], m):
		f *= 0.9
	return f

# ---- Flotte : allure, capacité, entretien ----

# Le navire le plus lent fixe l'allure, entre 0,85 et 1,15 de l'allure moyenne.
static func ratio(navires: Dictionary, types: Dictionary) -> float:
	var lent := 999.0
	var total := 0.0
	for k in types:
		total += types[k].sp
		if int(navires.get(k, 0)) > 0:
			lent = minf(lent, types[k].sp)
	if lent > 900 or types.is_empty():
		return 1.0
	return clampf(sqrt(lent / (total / types.size())), 0.85, 1.15)

# Places de transport : un régiment d'infanterie prend 1 place, de cavalerie 2, d'artillerie 3.
static func capacite(navires: Dictionary, types: Dictionary) -> int:
	var c := 0.0
	for k in types:
		if types[k].cap:
			c += int(navires.get(k, 0)) * types[k].cap
	return int(floor(c))

# Or par mois (navires.json, « entretien ») ; moitié prix à l'abri du port.
static func entretien(navires: Dictionary, types: Dictionary, abri: bool) -> float:
	var u := 0.0
	for k in types:
		u += int(navires.get(k, 0)) * types[k].up * (0.5 if abri else 1.0)
	return u

# Durées en jours : la flotte et les troupes ne bougent pas pendant ce temps.
static func duree_embarquement(regiments: int) -> float:
	return 0.35 + regiments * 0.03

static func duree_debarquement(regiments: int) -> float:
	return 0.45 + regiments * 0.03

# ---- Prévision de traversée (amirauté, bloc 152) ----

# points : [[x, y], …], le premier est le départ. cote_au_point(x, y) -> bool.
# mode : "large" ou "cote" (cabotage, × 0,85 le long des côtes).
static func traversee(navires: Dictionary, types: Dictionary, mode: String, points: Array, depart: float,
		cote_au_point: Callable) -> Dictionary:
	var x: float = points[0][0]
	var y: float = points[0][1]
	var t := depart
	var km := 0.0
	var large := 0.0
	var mauvais := 0.0
	var vitesse := ALLURE_LARGE * ratio(navires, types)
	for q in range(1, points.size()):
		var dx: float = points[q][0] - x
		var dy: float = points[q][1] - y
		var lg := sqrt(dx * dx + dy * dy)
		if lg == 0.0:
			continue
		var n := ceili(lg / PAS_ROUTE)
		var pas := lg / n
		for i in n:
			var u := x + dx * (i + 0.5) / n
			var v := y + dy * (i + 0.5) / n
			var m := mois_du_jour(t)
			var cote: bool = cote_au_point.call(u, v)
			var ll := Carte.lon_lat(u, v)
			var k := multiplicateur(u, v, dx / lg, dy / lg, m, cote) * multiplicateur_saison(m) \
				* (0.85 if cote and mode == "cote" else 1.0)
			var dt := pas / maxf(1.0, vitesse * k)
			t += dt
			if not cote:
				large += dt
			if ouragan(ll[0], ll[1], m) or tempete_hiver(ll[0], ll[1], m):
				mauvais += dt
		km += lg
		x = points[q][0]
		y = points[q][1]
	return {"km": int(floor(km + 0.5)), "jours": ceili(t - depart), "large": ceili(large), "risque": ceili(mauvais)}

# ---- Une journée en mer ----

# e : {lieu: "port ami" | "large" | "côte", eau, cale, vivres, jour, cote_amie, cote_hostile}.
# Rend {eau, cale, vivres, perte} ; perte = fraction des navires perdus ce jour.
static func journee(e: Dictionary) -> Dictionary:
	var eau: int = e.eau
	var cale: int = e.cale
	var vivres: int = e.vivres
	var perte := 0.0
	if e.lieu == "port ami":
		return {"eau": EAU, "cale": CALE, "vivres": VIVRES, "perte": 0.0}
	if e.lieu == "large" and cale > 0:
		# La cale baisse d'abord ; les vivres ne sont remis au plein que s'il en reste.
		cale -= 1
		eau = EAU
		vivres = VIVRES if cale > 0 else maxi(0, vivres - 1)
	elif e.lieu == "large":
		eau -= 1
		if eau < 0:
			perte = 0.04
		vivres = maxi(0, vivres - 1)
	else:
		eau = maxi(0, eau - 1) if e.get("cote_hostile", false) else EAU
		vivres = mini(VIVRES, vivres + 2) if e.get("cote_amie", false) else maxi(0, vivres - 1)
	if vivres <= 0 and int(e.jour) % 2 == 0:
		perte += 0.015
	return {"eau": eau, "cale": cale, "vivres": vivres, "perte": perte}

# ---- Coups de mer, convois, course, blocus ----

# Navires perdus par type pour une fraction : partie entière, plus un navire si le tirage
# tombe sous la partie décimale (l'ancien jeu arrondissait d'abord : un demi-navire de trop).
static func pertes(navires: Dictionary, types: Dictionary, fraction: float, tirer: Callable) -> Dictionary:
	var perdus := {}
	for k in types:
		var n := int(navires.get(k, 0))
		var x := n * fraction
		var l := int(floor(x))
		if float(tirer.call()) < x - l:
			l += 1
		perdus[k] = mini(n, l)
	return perdus

# Tempêtes visibles (bloc 064) : elles naissent dans une zone de mer, dérivent vers l'est
# et frappent les flottes prises dedans. Chance de naissance par jour, selon la saison.
static func naissance_tempete(saison: String) -> float:
	return {"Hiver": 0.16, "Automne": 0.08, "Printemps": 0.04, "Été": 0.015}.get(saison, 0.04)

# Tempête qui naît, pour cinq tirages : {rayon km, vx, vy km/j, jours, angle}.
static func nouvelle_tempete(t: Array) -> Dictionary:
	return {"rayon": 35.0 + t[0] * 45.0, "vx": 15.0 + t[1] * 40.0, "vy": (t[2] - 0.5) * 30.0,
		"jours": 3 + int(floor(t[3] * 5.0)), "angle": t[4] * 6.0}

# Chance qu'une tempête frappe une flotte prise dedans, et fraction perdue.
static func frappe_tempete(cote: bool) -> float:
	return 0.25 if cote else 0.45

static func fraction_tempete(tirage: float) -> float:
	return 0.06 + tirage * 0.16

# Zone d'ouragan ou de tempête d'hiver, au large : second tirage.
static func risque_zone(zone: String) -> float:
	return 0.035 if zone == "ouragan" else 0.02 if zone == "tempête" else 0.0

static func fraction_zone(zone: String, tirage: float) -> float:
	if zone == "ouragan":
		return 0.08 + tirage * 0.2
	if zone == "tempête":
		return 0.05 + tirage * 0.12
	return 0.0

# Convoi mal escorté (guerre × 4 < charge), chassé par une escadre ennemie de la zone.
# Règle du bloc 019, éteinte par le bloc 064 ; reprise en attendant la bataille navale.
static func convoi_expose(guerre: int, charge: int) -> bool:
	return charge > 0 and guerre * 4 < charge

static func risque_convoi(guerre: int, charge: int, patrouille: bool) -> float:
	if not convoi_expose(guerre, charge):
		return 0.0
	return (0.12 if guerre > 0 else 0.3) * (1.0 if patrouille else 0.6)

static func fraction_convoi(tirage: float) -> float:
	return 0.25 + tirage * 0.35

# Course : butin par jour d'une escadre de 5 navires de guerre au moins.
static func butin_course(guerre: int) -> int:
	return 2 + int(floor(guerre / 10.0 + 0.5))

# Revenu d'une ville côtière sous blocus et/ou dont les côtes sont pillées (les deux se cumulent).
static func revenu_cotier(revenu: int, blocus: bool, course: bool) -> int:
	var v := revenu
	if blocus:
		v = int(floor((v - 2) * 0.5 + 0.5))
	if course:
		v = int(floor(v * 0.6 + 0.5))
	return maxi(0, v)

# Forceurs de blocus : chance par jour d'une tentative, puis d'une prise par les bloqueurs.
static func tentative_forceur(siege: bool) -> float:
	return 0.3 if siege else 0.15

static func prise_forceur(bloqueurs: int, tempete: bool) -> float:
	return minf(0.92, (0.35 + bloqueurs / 40.0) * (0.6 if tempete else 1.0))

# Usure des navires (expéditions, outils/expeditions116.cjs) : de 0 à 30 points, +2 par mois
# passé au large, +10 dans une tempête ; chaque point retire 1 % de vitesse. Réparation au
# port ami : 1 or par navire et par tranche de 10 points (arrondi au-dessus).
const USURE_MAX := 30.0

static func usure_du_mois(usure: float, au_large: bool, tempete: bool) -> float:
	if not au_large:
		return usure
	return minf(USURE_MAX, usure + (10.0 if tempete else 2.0))

static func effet_usure(usure: float) -> float:
	return 1.0 - clampf(usure, 0.0, USURE_MAX) / 100.0

static func prix_reparation(navires: int, usure: float) -> int:
	return int(ceil(navires * clampf(usure, 0.0, USURE_MAX) / 10.0))
