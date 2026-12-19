extends Node2D

# Réseau des liaisons entre localités, repris de pilote180.gd : chemins en tirets
# entre bourgs et villes d'Europe quand les routes sont montrées (V), dès ×3,8,
# et ceux du lieu dont la fiche est ouverte surlignés dès ×2.
# Tracé du graphe de la simulation (carte.gd, voisins). Rien ici n'écrit l'état.

const Carte = preload("res://simulation/carte.gd")
const Lecture = preload("res://affichage/lecture.gd")

const ZOOM_SURLIGNE := 2.0
const ZOOM_RESEAU := 3.8
const VISIBLE := Rect2(-5, 75, 1610, 830)

var terrain
var scene
static var _paires := []        # [id a, id b, p a, p b] sur la carte, sans la mer
var _vue := []

# Les tronçons qui touchent une localité (le réseau détaillé d'Europe).
static func paires() -> Array:
	if not _paires.is_empty():
		return _paires
	for id in Carte.ids():
		var a := Carte.lieu(id)
		for v in Carte.voisins(id):
			if id >= v:
				continue
			var b := Carte.lieu(v)
			if a.origine != "localites" and b.origine != "localites":
				continue
			_paires.append([id, v, Lecture.vers_carte(a.lon, a.lat), Lecture.vers_carte(b.lon, b.lat)])
	return _paires

# Lieu dont la fiche est ouverte, "" sinon.
func choisi() -> String:
	if scene == null or not is_instance_valid(scene.get("ecran")):
		return ""
	var l = scene.ecran.get("lieu")
	return l if l is String else ""

func _process(_dt: float) -> void:
	if terrain == null:
		return
	var vue := [terrain.centre, terrain.zoom, terrain.paysage.routes, choisi()]
	if vue != _vue:
		_vue = vue
		queue_redraw()

func _draw() -> void:
	if terrain == null or terrain.zoom < ZOOM_SURLIGNE or not terrain.paysage.routes:
		return
	var choix := choisi()
	var reseau: bool = terrain.zoom >= ZOOM_RESEAU
	if not reseau and choix == "":
		return
	for paire in paires():
		var surbrillance: bool = choix != "" and (paire[0] == choix or paire[1] == choix)
		if not surbrillance and not reseau:
			continue
		var p: Vector2 = terrain.ecran(paire[2])
		var q: Vector2 = terrain.ecran(paire[3])
		if not Rect2(p, q - p).abs().grow(2).intersects(VISIBLE):
			continue
		if surbrillance:
			draw_line(p, q, Color("422d23cc"), 4, true)
			draw_dashed_line(p, q, Color("ffe09b"), 2.5, 7)
		else:
			draw_dashed_line(p, q, Color("523d31b8"), 2, 5)
			draw_dashed_line(p, q, Color("f5d69eaa"), 1.0, 5)
