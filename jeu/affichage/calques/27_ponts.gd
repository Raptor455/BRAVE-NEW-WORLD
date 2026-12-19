extends Node2D

# Ponts coupés (simulation/ponts.gd). Comme la V250 (campagne.gd:141-143), la liste est
# recopiée dans terrain.paysage.coupes : routes montrées, le paysage dessine un rond brun et
# une croix à la place du pont. Ce calque pose la même marque dès le zoom 2, routes montrées
# ou non, pour les ponts de la zone connue. Rien ici n'écrit l'état.

const Ponts = preload("res://simulation/ponts.gd")
const Lecture = preload("res://affichage/lecture.gd")

const ZOOM_MIN := 2.0
const BRUN := Color("502e28")
const CLAIR := Color("ffdfad")

var terrain
var pilote
var marques := []      # [position sur la carte] des ponts coupés connus
var _ids := []
var _lu := -1000
var _jour := -1
var _vue := []

func _process(_dt: float) -> void:
	if terrain == null or pilote == null or pilote.get("partie") == null:
		return
	var t := Time.get_ticks_msec()
	if t >= _lu + 500:
		_lu = t
		var monde = pilote.partie.monde
		var ids: Array = Ponts.coupes(monde).keys()
		ids.sort()
		var jour := floori(float(monde.etat.temps.jour))
		if ids != _ids or jour != _jour:
			_ids = ids
			_jour = jour
			_relire()
	var vue := [terrain.centre, terrain.zoom, _ids]
	if vue != _vue:
		_vue = vue
		queue_redraw()

func _relire() -> void:
	var paysage = terrain.get("paysage")
	if paysage != null:
		paysage.coupes = _ids.duplicate()
		paysage.queue_redraw()
	marques = []
	var geo = terrain.get("geo")
	for id in _ids:
		var p := Ponts.pont(id)
		if p.is_empty():
			continue
		if geo != null and geo.disponibles and not geo.revele(Vector2(p.x, p.y)):
			continue
		marques.append(Lecture.depuis_km(p.x, p.y))

func _draw() -> void:
	if terrain == null or terrain.zoom < ZOOM_MIN:
		return
	var r := clampf(2.5 * terrain.zoom, 5.0, 11.0)
	for m in marques:
		var e: Vector2 = terrain.ecran(m)
		if e.x < -20 or e.y < -20 or e.x > 1620 or e.y > 920:
			continue
		draw_circle(e, r, BRUN)
		var d := r * 0.5
		draw_line(e + Vector2(-d, -d), e + Vector2(d, d), CLAIR, 1.6, true)
		draw_line(e + Vector2(-d, d), e + Vector2(d, -d), CLAIR, 1.6, true)
