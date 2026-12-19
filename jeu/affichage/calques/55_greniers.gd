extends Node2D

# Calque des greniers (V250 : greniers.gd, reperes/etiqueter) : tant que l'écran
# Greniers du royaume (X) est ouvert, chaque marché de la couronne porte une pastille
# à son ton (pénurie, moins de 30 jours, 30 jours ou plus) et, quand la place le
# permet, une étiquette « Nom  N j ». Le marché choisi est cerclé d'or. Un clic sur
# une pastille ou une étiquette ouvre sa fiche dans l'écran.
# Lit l'écran et lecture_vivres.gd ; ne modifie rien. Contrat : affichage/calques/LISEZMOI.md.

const H = preload("res://affichage/theme.gd")
const LL = preload("res://affichage/lecture_lieu.gd")
const LV = preload("res://affichage/lecture_vivres.gd")
const Temps = preload("res://simulation/temps.gd")
const TV = preload("res://affichage/ecrans/textes_vivres.gd").T

const NUIT := Color("102633")
const FOND := Color("0c1c27f0")
const CADRE := Color("8c906e")

var terrain
var pilote
var scene
var _vue := []
var _marches := []
var _jour := -1
var _zones := {}     # id -> Rect2 cliquables
var _centre_sur := ""
var _retour := []    # [centre, zoom] d'avant l'ouverture, rendus à la fermeture (V250)

func _ecran():
	var e = scene.get("ecran") if scene != null else null
	return e if is_instance_valid(e) and e.get("greniers") == true else null

func _process(_dt: float) -> void:
	if terrain == null:
		return
	var e = _ecran()
	if e == null:
		if not _retour.is_empty():
			terrain.situer(_retour[0], _retour[1])
			_retour = []
		if not _marches.is_empty():
			_marches = []
			_jour = -1
			_centre_sur = ""
			queue_redraw()
		return
	var m = pilote.partie.monde
	var j := int(Temps.jour(m))
	if j != _jour:
		_jour = j
		_marches = e.marches()
		if _retour.is_empty():
			_retour = [terrain.centre, terrain.zoom]
			_cadrer()
	var choisi := String(e.marche)
	if choisi != _centre_sur:
		_centre_sur = choisi
		_montrer(choisi)
	var vue := [terrain.centre, terrain.zoom, _jour, choisi]
	if vue != _vue:
		_vue = vue
		queue_redraw()

# À l'ouverture, la carte embrasse tous les marchés, à droite de l'écran (V250 : cadrer).
func _cadrer() -> void:
	var r := Rect2()
	var vu := false
	for v in _marches:
		var q := LL.position(v.id)
		if q == Vector2.INF:
			continue
		r = r.expand(q) if vu else Rect2(q, Vector2.ZERO)
		vu = true
	if not vu:
		return
	var libre := Rect2(480, 80, 1080, 740)
	var z := clampf(minf(libre.size.x / maxf(r.size.x, 1.0), libre.size.y / maxf(r.size.y, 1.0)), 0.38, 3.0)
	terrain.situer(r.get_center() + (terrain.MILIEU - libre.get_center()) / z, z)

# Le marché choisi hors de la carte visible (à droite de l'écran) y est ramené.
func _montrer(id: String) -> void:
	if id == "":
		return
	var q := LL.position(id)
	if q == Vector2.INF:
		return
	var r := get_viewport_rect()
	var libre := Rect2(r.position + Vector2(470, 60), r.size - Vector2(500, 100))
	if not libre.has_point(terrain.ecran(q)):
		terrain.situer(q, terrain.zoom)

func _draw() -> void:
	_zones.clear()
	var e = _ecran()
	if e == null or _marches.is_empty():
		return
	var choisi := String(e.marche)
	var vue := get_viewport_rect()
	var titre := H.police("titre")
	var gras := H.police("gras")
	var pris := []
	var poses := []
	for v in _marches:
		var q := LL.position(v.id)
		if q == Vector2.INF:
			continue
		var p: Vector2 = terrain.ecran(q)
		if not vue.grow(-8).has_point(p) or p.x < 455:
			continue
		poses.append([v, p])
		pris.append(Rect2(p - Vector2.ONE * 7, Vector2.ONE * 14))
	# Étiquettes : le marché choisi d'abord, puis les plus menacés (ordre de la liste).
	poses.sort_custom(func(a, b): return a[0].id == choisi and b[0].id != choisi)
	var etiquettes := {}
	for d in poses:
		var v: Dictionary = d[0]
		var p: Vector2 = d[1]
		var w := clampf(titre.get_string_size(v.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 58, 96, 180)
		for dy in [0.0, -30.0, 30.0, -60.0, 60.0]:
			var pose := false
			for cote in [1, -1]:
				var r := Rect2((p + Vector2(14 if cote == 1 else -w - 14, dy - 13)).round(), Vector2(w, 26))
				if not vue.encloses(r) or r.position.x < 455 or pris.any(func(o): return o.intersects(r.grow(2))):
					continue
				etiquettes[v.id] = r
				pris.append(r)
				pose = true
				break
			if pose:
				break
	for d in poses:
		var v: Dictionary = d[0]
		var p: Vector2 = d[1]
		var ton := LV.couleur(v)
		if etiquettes.has(v.id):
			var r: Rect2 = etiquettes[v.id]
			var bout := Vector2(r.position.x if r.position.x > p.x else r.end.x, r.get_center().y)
			draw_line(p, bout, NUIT, 3.0, true)
			draw_line(p, bout, ton, 1.3, true)
	for d in poses:
		var v: Dictionary = d[0]
		var p: Vector2 = d[1]
		var ton := LV.couleur(v)
		var ici: bool = v.id == choisi
		if ici:
			draw_arc(p, 12, 0, TAU, 32, NUIT, 4, true)
			draw_arc(p, 12, 0, TAU, 32, H.OR, 2, true)
		draw_circle(p, 7, NUIT)
		draw_circle(p, 5, ton)
		_zones[v.id] = Rect2(p - Vector2.ONE * 8, Vector2.ONE * 16)
		if not etiquettes.has(v.id):
			continue
		var r: Rect2 = etiquettes[v.id]
		draw_style_box(H.boite(Color("274755") if ici else FOND, H.OR if ici else CADRE), r)
		draw_string(titre, r.position + Vector2(8, 19), v.nom, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 52, 15, H.IVOIRE)
		draw_string(gras, r.position + Vector2(r.size.x - 44, 18), TV.jours % v.jours, HORIZONTAL_ALIGNMENT_RIGHT, 38, 14, ton)
		_zones[v.id + "#"] = r

# Contrat des calques : un clic sur une pastille ou une étiquette ouvre la fiche du marché.
func clic(position: Vector2, droit: bool) -> bool:
	var e = _ecran()
	if droit or e == null:
		return false
	for k in _zones:
		if _zones[k].has_point(position):
			e.choisir_marche(String(k).trim_suffix("#"))
			queue_redraw()
			return true
	return false
