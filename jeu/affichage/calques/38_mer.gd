extends Node2D

# Carte de la mer et des colonies, sous les navires gravés (40_armees.gd) :
# - routes maritimes établies, en pointillé fin entre les mouillages ;
# - zones de colonisation (teinte du camp, liseré rouge si contestée) et forts dessinés par niveau ;
# - ports bloqués (anneau rouge) ;
# - pour chaque flotte en route : sillage en V et ombre portée (V250, marine.gd) ;
#   pour les flottes du joueur : cap en pointillé, cercle d'arrivée, lien vers la flotte suivie.
# Le calque lit l'état, ne l'écrit jamais. Contrat des calques : LISEZMOI.md.

const Lecture = preload("res://affichage/lecture.gd")
const Mer = preload("res://simulation/mer.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const CRegles = preload("res://simulation/colonisation_regles.gd")
const Geo = preload("res://geographie.gd")
const TM = preload("res://affichage/textes_mer.gd").T

const SABLE := Color("e8cf98")
const TURQUOISE := Color("7fe3d6")
const ENCRE := Color("081a27d6")
const ROUTE := Color(0.93, 0.88, 0.74, 0.45)
const ROUGE := Color("e0533f")
const ECRAN := Rect2(-120, -120, 1840, 1140)

var terrain
var pilote
var scene
var camp := ""
var _routes := []        # [[points carte]], refait quand les routes changent
var _routes_cle := ""
var _zones := []         # [{p, r, fond, contestee}]
var _forts := []         # [{p, niveau, fond, nom}]
var _blocus := []        # [carte]
var _flottes := []       # [{id, p, cap (carte), chemin [carte], suit, a_moi}]
var _pas := -1
var _lu := -1000
var _vue := []
var _calque_navires = null
var _cherche := false
var _fond := Node2D.new()    # routes, zones, forts, blocus : redessinés sur changement seulement
var _zones_cle := ""
var _contestees := {}

func _ready() -> void:
	_fond.show_behind_parent = true
	_fond.draw.connect(_dessiner_fond)
	add_child(_fond)

func _process(_dt: float) -> void:
	if terrain == null or pilote == null or pilote.get("partie") == null:
		return
	var monde = pilote.partie.monde
	var vue := [terrain.centre, terrain.zoom]
	# Relu au plus cinq fois par seconde : les navires glissent dans le calque du dessus.
	if monde.tick != _pas and Time.get_ticks_msec() - _lu > 200:
		_pas = monde.tick
		_lu = Time.get_ticks_msec()
		lire(monde)
		queue_redraw()
	elif vue != _vue or not _flottes.filter(func(f): return f.a_moi and not f.chemin.is_empty()).is_empty():
		queue_redraw()
	if vue != _vue:
		_fond.queue_redraw()
	_vue = vue

func lire(monde) -> void:
	camp = Lecture.camp_du_joueur(monde, pilote.joueur, pilote.mode)
	var fond_change := false
	var cle := str(Mer.routes(monde))
	if cle != _routes_cle:
		fond_change = true
		_routes_cle = cle
		_routes = []
		for r in Mer.routes(monde):
			var a := Grille.mouillage(r[0])
			var b := Grille.mouillage(r[1])
			if a.is_empty() or b.is_empty():
				continue
			var pts := [Lecture.depuis_km(a[0], a[1])]
			for q in Grille.trajet(a[0], a[1], b[0], b[1]):
				pts.append(Lecture.depuis_km(q[0], q[1]))
			_routes.append(pts)
	var Colonisation = monde.DOMAINES["colonisation"]
	var geo = terrain.get("geo")
	# Comme les flottes étrangères : rien n'est dessiné dans l'inconnu.
	var connu := func(p: Vector2) -> bool:
		return geo == null or not geo.disponibles or geo.revele(Geo.km(p))
	_zones = []
	var sources: Array = Colonisation.sources(monde)
	var cle_z := str(sources)
	if cle_z != _zones_cle:
		fond_change = true
		_zones_cle = cle_z
		_contestees = {}
		for s in sources:
			_contestees[s.id] = CRegles.maitre(s.x, s.y, sources).get("contestee", false)
	var avant := str([_zones.size(), _forts.size(), _blocus])
	for s in sources:
		if not connu.call(Lecture.depuis_km(s.x, s.y)):
			continue
		var contestee: bool = _contestees.get(s.id, false)
		_zones.append({"p": Lecture.depuis_km(s.x, s.y), "r": CRegles.rayon(s), "contestee": contestee,
			"fond": Lecture.couleurs_du_camp(monde, s.puissance)[0]})
	_forts = []
	var forts: Dictionary = Colonisation.forts(monde)
	for id in forts:
		var f: Dictionary = forts[id]
		if f.camp != camp and not connu.call(Lecture.depuis_km(f.x, f.y)):
			continue
		_forts.append({"p": Lecture.depuis_km(f.x, f.y), "niveau": str(f.get("niveau", "blockhaus")),
			"fond": Lecture.couleurs_du_camp(monde, str(f.camp))[0], "nom": str(f.get("nom", "")),
			"fiche": TM.fort % [str(f.get("nom", "")), Colonisation.NIVEAU_NOM.get(str(f.get("niveau", "")), ""),
				_nom_camp(monde, str(f.camp)), int(f.get("garnison", 0)), int(f.get("vivres", 0))]})
	_blocus = []
	for port in monde.etat["mer"].get("blocus", {}):
		var m := Grille.mouillage(port)
		if not m.is_empty() and connu.call(Lecture.depuis_km(m[0], m[1])):
			_blocus.append(Lecture.depuis_km(m[0], m[1]))
	if fond_change or avant != str([_zones.size(), _forts.size(), _blocus]):
		_fond.queue_redraw()
	_flottes = []
	for id in Mer.flottes(monde):
		var f: Dictionary = Mer.flotte(monde, id)
		var p := Lecture.depuis_km(f.x, f.y)
		var a_moi: bool = f.camp == camp
		if not a_moi and not connu.call(p):
			continue
		var chemin: Array = f.chemin.map(func(q): return Lecture.depuis_km(q[0], q[1]))
		_flottes.append({"id": id, "p": p, "chemin": chemin, "suit": str(f.get("suit", "")), "a_moi": a_moi,
			"port": str(f.port) != ""})

static func _nom_camp(monde, camp: String) -> String:
	var c: Dictionary = Lecture.compagnies(monde).get(camp, {})
	if not c.is_empty():
		return str(c.get("nom", camp))
	return str(preload("res://simulation/donnees.gd").lire("puissances").get("puissances", {}).get(camp, {}).get("nom", camp))

# Clic gauche sur un fort : sa fiche (niveau, pavillon, garnison, vivres) en annonce.
func clic(s: Vector2, droit: bool) -> bool:
	if droit or terrain == null:
		return false
	for fo in _forts:
		if terrain.ecran(fo.p).distance_to(s) < 14.0:
			if scene != null and "interface" in scene:
				scene.interface.annoncer(fo.fiche, 6.0)
			return false     # la scène traite aussi le clic (choix ou désélection)
	return false

# Position dessinée par le calque des navires (il glisse entre deux pas), sinon celle de l'état.
func _vu(f: Dictionary) -> Vector2:
	if not _cherche and scene != null:
		_cherche = true
		for c in scene.get("calques"):
			if c != self and c.get("vus") is Dictionary:
				_calque_navires = c
	if _calque_navires != null:
		var v: Dictionary = _calque_navires.vus.get(f.id, {})
		if v.get("p") is Vector2:
			return v.p
	return f.p

func _dessiner_fond() -> void:
	if terrain == null:
		return
	var z: float = terrain.zoom
	for pts in _routes:
		_pointilles(_fond, pts, ROUTE, 1.2, 6.0)
	for zo in _zones:
		var c: Vector2 = terrain.ecran(zo.p)
		var r: float = zo.r * z
		if r < 3.0 or not ECRAN.grow(r).has_point(c):
			continue
		_fond.draw_circle(c, r, Color(zo.fond, 0.13))
		_fond.draw_arc(c, r, 0, TAU, 48, ROUGE if zo.contestee else Color(zo.fond, 0.7), 1.6 if zo.contestee else 1.0, true)
	for fo in _forts:
		var c: Vector2 = terrain.ecran(fo.p)
		if ECRAN.has_point(c):
			_fort(_fond, c, fo, z)
	for b in _blocus:
		var c: Vector2 = terrain.ecran(b)
		if ECRAN.has_point(c):
			for i in 12:
				_fond.draw_arc(c, 22, TAU * i / 12.0, TAU * (i + 0.5) / 12.0, 6, ROUGE, 2.5, true)

func _draw() -> void:
	if terrain == null:
		return
	var z: float = terrain.zoom
	var par_id := {}
	for f in _flottes:
		par_id[f.id] = f
	for f in _flottes:
		var s := terrain.ecran(_vu(f)) as Vector2
		if f.a_moi and par_id.has(f.suit):
			var g := terrain.ecran(_vu(par_id[f.suit])) as Vector2
			if s.distance_to(g) > 30.0:
				draw_dashed_line(s, g, TURQUOISE, 1.7, 5.0, true, true)
		if f.a_moi and not f.chemin.is_empty() and f.suit == "":
			_pointilles(self, [_vu(f)] + f.chemin, SABLE, 2.4, 8.0, true)
			var fin: Vector2 = terrain.ecran(f.chemin.back())
			if ECRAN.has_point(fin):
				draw_arc(fin, 12, 0, TAU, 42, SABLE, 2.5, true)
				draw_arc(fin, 17, 0, TAU, 42, Color(SABLE, 0.6), 1.0, true)
		if not ECRAN.has_point(s) or f.port:
			continue
		var e := clampf(0.55 + z * 0.069, 0.54, 1.6)
		# Ombre portée sous la coque.
		draw_set_transform(s + Vector2(0, 6 * e), 0, Vector2(e, e * 0.19))
		draw_circle(Vector2.ZERO, 29, Color("061b2488"))
		draw_set_transform(Vector2.ZERO)
		if not f.chemin.is_empty():
			var dir: Vector2 = (s - terrain.ecran(f.chemin[0])).normalized()
			for i in [-1, 1]:
				var n: Vector2 = dir.orthogonal() * i
				draw_line(s, s + e * (dir * 75 + n * 18), Color("eef8eac0"), 2.8 * e, true)

func _pointilles(cible: CanvasItem, pts: Array, couleur: Color, epaisseur: float, tiret: float, ombre := false) -> void:
	var p: Vector2 = terrain.ecran(pts[0])
	for i in range(1, pts.size()):
		var q: Vector2 = terrain.ecran(pts[i])
		if Rect2(p, q - p).abs().grow(4).intersects(ECRAN):
			if ombre:
				cible.draw_line(p, q, ENCRE, epaisseur + 2.6, true)
			cible.draw_dashed_line(p, q, couleur, epaisseur, tiret, true, true)
		p = q

# Fort étoilé : quatre bastions, plus grand selon le niveau (blockhaus, palissade, bastion).
func _fort(cible: CanvasItem, c: Vector2, fo: Dictionary, z: float) -> void:
	var t: float = {"blockhaus": 5.0, "palissade": 7.0, "bastion": 9.0}.get(fo.niveau, 6.0) * clampf(z / 3.0, 0.8, 2.2)
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		pts.append(c + Vector2.from_angle(a) * (t if i % 2 == 0 else t * 0.55))
	cible.draw_colored_polygon(pts, fo.fond)
	pts.append(pts[0])
	cible.draw_polyline(pts, Color("2b1d10"), 1.5, true)
	if z >= 4.0 and fo.nom != "":
		cible.draw_string(ThemeDB.fallback_font, c + Vector2(t + 4, 4), fo.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("2b1d10"))
