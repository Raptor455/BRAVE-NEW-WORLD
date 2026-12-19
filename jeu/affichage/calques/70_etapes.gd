extends Node2D

# Étapes (touche E), reprises de villes.gd (graduations) et etat_major.gd :
# trois cercles de 1, 2 et 3 fois n km à vol d'oiseau autour de l'armée choisie,
# avec leur repère, la distance sous le nom des villes (lieux majeurs) écrites sur la carte,
# et le cartouche « Depuis … » en haut à gauche (× pour fermer).
# Les cercles sont tracés en km de la simulation puis reprojetés (geographie.nord).
# Rien ici ne touche l'état du jeu.

const H = preload("res://affichage/theme.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Geo = preload("res://geographie.gd")
const T = preload("res://affichage/textes_outils.gd").T

const CARTOUCHE := Rect2(22, 66, 373, 56)
const FERMER := Rect2(348, 78, 32, 32)
const CADRE := Rect2(6, 62, 1588, 832)

var terrain
var pilote
var scene
var actif := false
var origine := Vector2.INF   # position de l'armée, en km
var portee := 0.0            # espacement des cercles, en km
var anneaux: Array = []      # trois PackedVector2Array sur la carte
var reperes: Array = []      # rectangles des repères « n km » posés à l'écran
var _vue := []
var _dessine := false        # le cartouche (et son ×) est à l'écran

func _ready() -> void:
	add_to_group("etapes_carte")

# Pas des cercles : 1, 2 ou 5 fois une puissance de dix (villes.gd, intervalle).
static func intervalle(longueur: float) -> float:
	var puissance := pow(10.0, floorf(log(maxf(0.001, longueur)) / log(10.0)))
	var ratio: float = longueur / puissance
	return puissance * (5.0 if ratio >= 5.0 else (2.0 if ratio >= 2.0 else 1.0))

func _choisie() -> String:
	return str(scene.pions.choisi) if scene != null and scene.get("pions") != null else ""

func _nom(id: String) -> String:
	for n in Lecture.pions(pilote.partie.monde):
		if str(n.get("id", "")) == id:
			return str(n.get("nom", id))
	return id

# Rend le texte à annoncer.
func basculer() -> String:
	if not actif and (_choisie() == "" or pilote == null or not Lecture.Mer.flotte(pilote.partie.monde, _choisie()).is_empty()):
		return T.etapes_sans_armee
	actif = not actif
	queue_redraw()
	return ""

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_E and not e.ctrl_pressed \
			and not (scene != null and is_instance_valid(scene.get("ecran"))):
		var texte := basculer()
		if texte != "" and scene != null and scene.get("interface") != null:
			scene.interface.annoncer(texte)
		get_viewport().set_input_as_handled()

# Le × du cartouche ferme les étapes.
func clic(position: Vector2, droit: bool) -> bool:
	if actif and _dessine and not droit and FERMER.has_point(position):
		actif = false
		queue_redraw()
		return true
	return false

func zones() -> Array:
	return ([CARTOUCHE] + reperes) if actif else []

# Recalcule les cercles si l'armée a bougé ou si le zoom change l'espacement.
func preparer() -> bool:
	var id := _choisie()
	if id == "":
		return false
	var p: Vector2 = Lecture.position_armee(pilote.partie.monde, id)
	if p == Vector2.INF:
		return false
	var km := Geo.km(p)
	var rayon := intervalle(172.0 / terrain.zoom)
	if km != origine or rayon != portee:
		origine = km
		portee = rayon
		anneaux.clear()
		for rang in range(1, 4):
			var pts := PackedVector2Array()
			for i in 129:
				pts.append(Geo.nord(km + Vector2.from_angle(i * TAU / 128.0) * rang * rayon))
			anneaux.append(pts)
	return true

func _process(_dt: float) -> void:
	if not actif or terrain == null or pilote == null:
		return
	if _choisie() == "":
		actif = false
		queue_redraw()
		return
	var vue := [terrain.centre, terrain.zoom, Lecture.position_armee(pilote.partie.monde, _choisie())]
	if vue != _vue:
		_vue = vue
		queue_redraw()

func _calque_villes() -> Node:
	for c in (scene.get("calques") if scene != null else []):
		if c.get("poses") != null and c.has_method("lieu_sous"):
			return c
	return null

func _draw() -> void:
	reperes.clear()
	_dessine = false
	if not actif or terrain == null or not preparer():
		return
	_dessine = true
	var gras := H.police("gras")
	var titre := H.police("titre")
	var trans := Transform2D(0, Vector2.ONE * terrain.zoom, 0, terrain.MILIEU - terrain.centre * terrain.zoom)
	var libres: Array = [Rect2(0, 0, 1600, 82), CARTOUCHE.grow(4), Rect2(1170, 646, 430, 254), Rect2(8, 657, 401, 240)]
	for i in anneaux.size():
		var ligne: PackedVector2Array = trans * anneaux[i]
		draw_polyline(ligne, Color("27352f8c"), 3.0, true)
		draw_polyline(ligne, Color("fff1afd4"), 1.3, true)
		for k in [7, 4, 12, 119, 56, 37, 72, 99, 85]:
			var q: Vector2 = ligne[k]
			var r := Rect2(q - Vector2(35, 12), Vector2(70, 24))
			if not CADRE.encloses(r.grow(4)) or libres.any(func(o): return o.intersects(r.grow(4))):
				continue
			libres.append(r)
			reperes.append(r)
			draw_style_box(H.boite(H.NUIT, H.OR, 10), r)
			_centre(gras, q + Vector2(0, 5), "%d km" % roundi((i + 1) * portee), 13, H.OR)
			break
	# La distance sous le nom des villes écrites sur la carte.
	var v := _calque_villes()
	for pose in (v.poses if v != null else []):
		var plaque: Rect2 = pose.get("plaque", Rect2())
		if not plaque.has_area() or not pose.n.get("majeur", false):
			continue
		var d := origine.distance_to(Geo.km(pose.n.p))
		var r := Rect2(plaque.get_center().x - 30, plaque.end.y + 1, 60, 17)
		if libres.any(func(o): return o.intersects(r)):
			continue
		draw_style_box(H.boite(H.NUIT, H.CUIVRE, 5), r)
		_centre(gras, r.get_center() + Vector2(0, 4.5), ("%.1f km" % d).replace(".", ","), 11, H.OR)
	# Cartouche « Depuis … ».
	H.ecrin(self, CARTOUCHE)
	draw_string(titre, CARTOUCHE.position + Vector2(18, 24), T.etapes_depuis % _nom(_choisie()), HORIZONTAL_ALIGNMENT_LEFT, 300, 17, H.IVOIRE)
	draw_string(gras, CARTOUCHE.position + Vector2(18, 44), T.etapes_cercles % int(portee), HORIZONTAL_ALIGNMENT_LEFT, 300, 14, H.OR)
	draw_style_box(H.boite(H.NUIT, H.CUIVRE, 6), FERMER)
	_centre(gras, FERMER.get_center() + Vector2(0, 7), "×", 20, H.IVOIRE)

func _centre(police: Font, p: Vector2, texte: String, taille: int, couleur: Color) -> void:
	var w := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	draw_string(police, p - Vector2(w / 2, 0), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, couleur)
