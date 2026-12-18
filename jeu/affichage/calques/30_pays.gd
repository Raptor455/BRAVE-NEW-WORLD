extends Node2D

# Noms des pays en grandes lettres à l'échelle de l'Europe, repris de
# cartographe.gd (noms) : lettres espacées pour les grands royaumes, fondu
# avec les couleurs politiques, jamais sur la barre, les boutons ni les armées.
# Un nom n'est écrit que si son ancre est encore dans une province du pays.

const H = preload("res://affichage/theme.gd")
const Lecture = preload("res://affichage/lecture.gd")

# Ancres de la vue nord 1607 (longitude, latitude) et corps des grands pays.
const ANCRES := {
	"fra": [0.20, 46.16], "ang": [-2.23, 53.23], "esp": [-3.70, 41.66], "por": [-8.08, 40.42],
	"dan": [9.36, 56.48], "emp": [11.6, 50.0], "hol": [5.7, 52.95], "sue": [15.2, 58.4],
}
const TAILLES := {"fra": 25, "ang": 24, "esp": 25, "por": 16, "emp": 22, "sue": 20, "dan": 16, "hol": 15}
const ZOOM_MAX := 2.5        # au-delà, la carte est régionale : plus de noms de pays
const VUE := Rect2(39, 60, 1522, 798)
const BORDS := Rect2(10, 60, 1580, 830)
# Barre du haut, cartouche de la date, écrin des boutons de carte, échelle.
const INTERDITS := [Rect2(0, 0, 1600, 60), Rect2(690, 0, 220, 95), Rect2(1230, 630, 370, 270)]

var terrain
var scene
var cadrage := []        # [id, position sur la carte, corps], grands pays d'abord
var zones_pays := {}     # id -> rectangle écrit, pour les tests et les autres calques
var _vue := []
var _ancres := {}        # [id, révision des frontières] -> point où écrire
var _lu := 0             # dernier redessin pour suivre les armées qui bougent

func _ready() -> void:
	if terrain == null or not terrain.geo.disponibles:
		return
	for id in ANCRES:
		cadrage.append([id, Lecture.vers_carte(ANCRES[id][0], ANCRES[id][1]), TAILLES[id]])
	# Les autres pays et les grandes nations d'Amérique : corps selon leur rang
	# (5 : 18, 4 : 16, sinon 15), pour que les Powhatans se lisent à l'échelle des Amériques.
	for l in terrain.geo.references.get("noms", []):
		if not ANCRES.has(l[0]) and l[2] >= 2:
			cadrage.append([l[0], terrain.vec(l[1]), {5: 18, 4: 16}.get(int(l[2]), 15)])

func _process(_dt: float) -> void:
	if terrain == null:
		return
	var vue := [terrain.centre, terrain.zoom, terrain.geo.poids, terrain.geo.revision_frontieres]
	# Les pions bougent : les noms se replacent deux fois par seconde au plus.
	var t := Time.get_ticks_msec()
	if vue != _vue or t >= _lu + 500:
		_vue = vue
		_lu = t
		queue_redraw()

# Rectangles occupés par les autres calques (armées, flottes) et l'interface.
func _obstacles() -> Array:
	var o: Array = INTERDITS.duplicate()
	for c in (scene.get("calques") if scene != null else []):
		if c != self and c.has_method("zones"):
			for z in c.zones():
				if z is Rect2:
					o.append(z)
	# Les capitales et grandes villes gardent leur nom : le pays se décale.
	for n in Lecture.noms_de_lieux():
		if n.rang > 0:
			break
		o.append(Rect2(terrain.ecran(n.p) - Vector2(60, 34), Vector2(160, 70)))
	return o

# Le pays tient-il la province sous ce point ?
func tient(id: String, p: Vector2) -> bool:
	var g = terrain.geo
	var prov: Dictionary = g.point(p)
	return not prov.is_empty() and prov.province >= 0 and prov.province < g.proprietaires.size() and g.proprietaires[prov.province] == id

# Point où écrire le nom : l'ancre si le pays la tient encore, sinon le point
# le plus proche qu'il tient, cherché en anneaux jusqu'à 600 km (ancre dans un
# lac comme en Suède, ou sur une côte découpée comme chez les Kalinagos).
# Vector2.INF si le pays n'a plus rien autour. Gardé jusqu'au prochain changement de frontières.
func ancre(id: String, depart: Vector2) -> Vector2:
	var cle := [id, terrain.geo.revision_frontieres]
	if _ancres.has(cle):
		return _ancres[cle]
	var trouve := Vector2.INF
	if tient(id, depart):
		trouve = depart
	else:
		for rayon in range(25, 625, 25):
			for i in 16:
				var q: Vector2 = depart + Vector2.from_angle(TAU * i / 16.0) * rayon
				if tient(id, q):
					trouve = q
					break
			if trouve != Vector2.INF:
				break
	if trouve != Vector2.INF:
		_ancres[cle] = trouve
	return trouve

func _draw() -> void:
	zones_pays.clear()
	var g = terrain.geo if terrain != null else null
	if g == null or not g.disponibles or g.poids < 0.15 or terrain.zoom > ZOOM_MAX:
		return
	var police := H.police("titre")
	var obstacles := _obstacles()
	var alpha := smoothstep(0.16, 0.85, g.poids)
	for ligne in cadrage:
		var id: String = ligne[0]
		if not g.references.pays.has(id):
			continue
		var centre := ancre(id, ligne[1])
		var p: Vector2 = terrain.ecran(centre)
		if centre == Vector2.INF or not VUE.has_point(p):
			continue
		var corps: int = ligne[2]
		if corps < 16 and terrain.zoom < 0.52 and id != "hol" and id != "sui":
			continue
		var texte := str(g.references.pays[id][0]).to_upper()
		if corps >= 20:
			texte = " ".join(texte.split(""))
		var w := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
		for d in [Vector2(0, 0), Vector2(0, -34), Vector2(0, 35), Vector2(0, -56), Vector2(0, 55), Vector2(-w * 0.5 - 50, 0), Vector2(w * 0.5 + 50, 0)]:
			var q: Vector2 = p + d
			var r := Rect2(q - Vector2(w / 2 + 5, corps * 0.6 + 4), Vector2(w + 10, corps * 1.2 + 8))
			if not BORDS.encloses(r) or obstacles.any(func(o): return o.intersects(r)):
				continue
			var o := q + Vector2(-w / 2, corps * 0.33)
			draw_string_outline(police, o, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, 5, Color(H.NUIT, 0.55 * alpha))
			draw_string(police, o, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Color(H.IVOIRE, alpha))
			obstacles.append(r)
			zones_pays[id] = r
			break
