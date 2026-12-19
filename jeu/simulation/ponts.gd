extends RefCounted

# Ponts coupés (V250, bloc 013 : cutBridge, bridgesDaily, legsBlocked).
# Un pont est là où une route franchit un fleuve ou un bras de mer (donnees/1607/ponts.json).
# Chaque jour :
# - une armée arrêtée à 2 km d'un pont coupé qu'elle rebâtit avance son chantier ;
# - au bout de 120 jours, les gens du pays rebâtissent s'il n'y a plus d'armée étrangère à 25 km ;
# - une armée de l'ordinateur arrêtée près d'un pont coupé de ses terres, sans ennemi à 20 km,
#   le rebâtit (20 or) ;
# - l'ordinateur coupe (une chance sur trois environ) le pont de ses terres qu'une armée ennemie
#   s'apprête à franchir dans ses 60 prochains km, s'il tient une ville à 15 km du pont.
# Une armée ne franchit pas un pont coupé : elle s'arrête devant, et les nouveaux trajets
# font le tour (Marche lit tronçons_coupés et bloque).
#
# État : monde.etat["ponts"] = {id: {jour, par, chantier?: {reste, total, armee}}}, créé au
# premier pont coupé (une partie sans pont coupé ne porte rien de plus).

const Carte = preload("res://simulation/carte.gd")
const Donnees = preload("res://simulation/donnees.gd")
const Temps = preload("res://simulation/temps.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Economie = preload("res://simulation/economie.gd")

const COUT := 20.0
const TRAVAUX := {"mer": 14, "route": 10, "via": 10}   # jours ; 5 pour une piste
const PRES_KM := 2.0
const HABITANTS_JOURS := 120.0
const HABITANTS_KM := 25.0
const ENNEMI_KM := 20.0
const REGARD_KM := 60.0
const VILLE_KM := 15.0
const TROP_PRES_KM := 3.0
const CHANCE := 0.35
const SUR_LA_ROUTE_KM := 0.3
const DEVANT_KM := 0.3
const COLONIES := ["site", "c", "m"]   # pas une ville pour couper un pont (V250 : !n.col)

const TEXTES := {
	"pont": "le pont sur %s",
	"pont_mer": "le pont du bras de mer près de %s",
	"coupe": "%s coupe %s devant %s.",
	"rebati": "%s a rebâti %s.",
	"habitants": "Les gens du pays ont rebâti %s.",
	"arret": "%s s'arrête : %s est coupé.",
}

static var _liste := []
static var _par_id := {}
static var _par_troncon := {}

# ---- Données ----

static func ponts() -> Array:
	if _liste.is_empty():
		for p in Donnees.lire("ponts").get("ponts", []):
			_par_id[p.id] = _liste.size()
			_liste.append(p)
			_par_troncon.get_or_add(cle(p.a, p.b), []).append(p)
	return _liste

static func pont(id: String) -> Dictionary:
	ponts()
	return _liste[_par_id[id]] if _par_id.has(id) else {}

static func cle(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

static func du_troncon(a: String, b: String) -> Array:
	ponts()
	return _par_troncon.get(cle(a, b), [])

static func nom(p: Dictionary) -> String:
	if p.get("mer", false):
		return TEXTES.pont_mer % String(Carte.lieu(p.a).get("nom", p.a))
	return TEXTES.pont % String(p.riviere)

static func travaux(p: Dictionary) -> int:
	return TRAVAUX.get("mer" if p.get("mer", false) else String(p.get("route", "")), 5)

# Côté du territoire : le maître du bout du tronçon le plus proche du pont.
static func maitre(monde, p: Dictionary) -> String:
	var a := Carte.lieu(p.a)
	var b := Carte.lieu(p.b)
	var da := pow(float(a.x) - p.x, 2) + pow(float(a.y) - p.y, 2)
	var db := pow(float(b.x) - p.x, 2) + pow(float(b.y) - p.y, 2)
	return Troupes.maitre(monde, p.a if da < db else p.b)

# ---- État ----

static func coupes(monde) -> Dictionary:
	return monde.etat.get("ponts", {})

static func coupe(monde, id: String) -> bool:
	return coupes(monde).has(id)

# Tronçons fermés par un pont coupé : {cle(a, b): true}.
static func troncons_coupes(monde) -> Dictionary:
	var r := {}
	for id in coupes(monde):
		var p := pont(id)
		if not p.is_empty():
			r[cle(p.a, p.b)] = true
	return r

static func couper(monde, id: String, camp: String) -> void:
	if pont(id).is_empty():
		return
	monde.etat.get_or_add("ponts", {})[id] = {"jour": Temps.jour(monde), "par": camp}

# Une armée commence (ou reprend) le chantier : 20 or au premier jour. Faux si la caisse est vide.
static func rebatir(monde, id: String, armee: String) -> bool:
	var e: Dictionary = coupes(monde).get(id, {})
	var p := pont(id)
	if e.is_empty() or p.is_empty():
		return false
	if not e.has("chantier"):
		if not Economie.payer(monde, Troupes.armee(monde, armee).get("camp", ""), COUT):
			return false
		e.chantier = {"reste": travaux(p), "total": travaux(p), "armee": ""}
	e.chantier.armee = armee
	return true

# ---- Pas quotidien (appelé par la marche au premier pas du jour) ----

static func jour(monde, positions: Dictionary, en_route: Array) -> void:
	if coupes(monde).is_empty() and en_route.is_empty():
		return
	var jour_ := Temps.jour(monde)
	var armees := Troupes.armees(monde)
	for id in coupes(monde).keys():
		var e: Dictionary = coupes(monde)[id]
		var p := pont(id)
		var ch: Dictionary = e.get("chantier", {})
		if not ch.is_empty() and ch.armee != "":
			var a: String = ch.armee
			if positions.has(a) and not en_route.has(a) and _km(positions[a], p) < PRES_KM:
				ch.reste -= 1
				if ch.reste <= 0:
					coupes(monde).erase(id)
					Troupes._avis(monde, armees[a].camp, TEXTES.rebati % [armees[a].nom, nom(p)])
					continue
			else:
				ch.armee = ""
		var o := maitre(monde, p)
		if jour_ - float(e.jour) > HABITANTS_JOURS and not _armee_autour(monde, positions, p, HABITANTS_KM,
				func(c): return o != "" and c != o):
			coupes(monde).erase(id)
			Troupes._avis(monde, o, TEXTES.habitants % nom(p))
	# L'ordinateur rebâtit les ponts de ses terres quand l'ennemi s'est éloigné.
	if not coupes(monde).is_empty():
		for a in positions:
			if en_route.has(a) or not armees.has(a):
				continue
			var camp: String = armees[a].camp
			if not Troupes.ordinateur(monde, camp):
				continue
			var p := _plus_proche(positions[a], PRES_KM)
			if p.is_empty() or not coupe(monde, p.id) or coupes(monde)[p.id].has("chantier") \
					or maitre(monde, p) != camp:
				continue
			if not _armee_autour(monde, positions, p, ENNEMI_KM, func(c): return Diplomatie.en_guerre_de(monde, camp, c)):
				rebatir(monde, p.id, a)

# Pour chaque armée en marche : les ponts de l'ordinateur sur ses 60 prochains km.
# etapes : celles de la colonne ; rend les ponts coupés à cet instant.
static func devant(monde, id: String, x: float, y: float, etapes: Array) -> void:
	var camp: String = Troupes.armee(monde, id).get("camp", "")
	if camp == "":
		return
	var px := x
	var py := y
	var km := 0.0
	for e in etapes:
		km += sqrt(pow(e.x - px, 2) + pow(e.y - py, 2))
		if km > REGARD_KM:
			break
		for p in du_troncon(String(e.get("de", "")), String(e.get("sur", ""))):
			if coupe(monde, p.id) or not _devant(p, px, py, e.x, e.y):
				continue
			var o := maitre(monde, p)
			if o == "" or o == camp or not Troupes.ordinateur(monde, o) or not Diplomatie.en_guerre_de(monde, o, camp):
				continue
			if sqrt(pow(x - p.x, 2) + pow(y - p.y, 2)) < TROP_PRES_KM or not _ville_de(monde, o, p):
				continue
			if monde.hasard.reel() < CHANCE:
				couper(monde, p.id, o)
				Troupes._avis(monde, camp, TEXTES.coupe % [_nom_camp(o), nom(p), Troupes.armee(monde, id).nom])
		px = e.x
		py = e.y

# Rang de la première étape qui franchirait un pont coupé, et le pont : [rang, pont] ou [].
# Le pont est sur le segment qui mène à cette étape (depuis x, y ou l'étape d'avant).
static func barrage(monde, x: float, y: float, etapes: Array) -> Array:
	return parmi(liste_coupes(monde), x, y, etapes)

# Ponts coupés (fiches de ponts.json).
static func liste_coupes(monde) -> Array:
	var r := []
	for id in coupes(monde):
		if not pont(id).is_empty():
			r.append(pont(id))
	return r

static func parmi(liste: Array, x: float, y: float, etapes: Array) -> Array:
	if liste.is_empty():
		return []
	var fermes := {}
	for p in liste:
		fermes.get_or_add(cle(p.a, p.b), []).append(p)
	var px := x
	var py := y
	for i in etapes.size():
		var e: Dictionary = etapes[i]
		for p in fermes.get(cle(String(e.get("de", "")), String(e.get("sur", ""))), []):
			if _devant(p, px, py, e.x, e.y):
				return [i, p]
		px = e.x
		py = e.y
	return []

# Point où s'arrêter devant le pont, en venant de (px, py).
static func devant_le_pont(p: Dictionary, px: float, py: float) -> Array:
	var d := sqrt(pow(px - p.x, 2) + pow(py - p.y, 2))
	if d <= DEVANT_KM:
		return [px, py]
	return [p.x + (px - p.x) * DEVANT_KM / d, p.y + (py - p.y) * DEVANT_KM / d]

# ---- Outils ----

static func _km(pos: Array, p: Dictionary) -> float:
	return sqrt(pow(pos[0] - p.x, 2) + pow(pos[1] - p.y, 2))

static func _plus_proche(pos: Array, rayon: float) -> Dictionary:
	var meilleur := {}
	var d := rayon
	for p in ponts():
		if absf(p.x - pos[0]) >= d or absf(p.y - pos[1]) >= d:
			continue
		var k := _km(pos, p)
		if k < d:
			d = k
			meilleur = p
	return meilleur

static func _armee_autour(monde, positions: Dictionary, p: Dictionary, rayon: float, camp_vise: Callable) -> bool:
	var armees := Troupes.armees(monde)
	for a in positions:
		if armees.has(a) and _km(positions[a], p) < rayon and camp_vise.call(String(armees[a].camp)):
			return true
	return false

static func _ville_de(monde, camp: String, p: Dictionary) -> bool:
	for id in Carte.ids():
		var f := Carte.lieu(id)
		if absf(float(f.x) - p.x) < VILLE_KM and absf(float(f.y) - p.y) < VILLE_KM \
				and not COLONIES.has(String(f.get("genre", ""))) and Troupes.maitre(monde, id) == camp \
				and sqrt(pow(float(f.x) - p.x, 2) + pow(float(f.y) - p.y, 2)) < VILLE_KM:
			return true
	return false

static func _nom_camp(camp: String) -> String:
	var p: Dictionary = Donnees.lire("puissances").get("puissances", {}).get(camp, {})
	return String(p.get("nom", camp))

# Le pont est sur le segment, en avant du départ (un pont derrière soi ne barre rien,
# comme la V250 qui écartait t < 0 et t > 1).
static func _devant(p: Dictionary, ax: float, ay: float, bx: float, by: float) -> bool:
	var dx := bx - ax
	var dy := by - ay
	var l2 := dx * dx + dy * dy
	if l2 < 1e-12:
		return false
	var t: float = ((p.x - ax) * dx + (p.y - ay) * dy) / l2
	if t <= 0.0 or t > 1.0:
		return false
	return sqrt(pow(ax + dx * t - p.x, 2) + pow(ay + dy * t - p.y, 2)) <= SUR_LA_ROUTE_KM
