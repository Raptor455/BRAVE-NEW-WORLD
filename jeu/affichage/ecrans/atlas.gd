extends Control

# Atlas (J), repris d'atlas.gd : carte générale de tout le monde connu, dans la
# projection de calcul (km), et une loupe à quatre grossissements qu'on promène
# sans déplacer la caméra. Le contour blanc situe la vue de campagne ; « Centrer
# la campagne » y mène. Ne touche que la vue, jamais l'état du jeu.

signal ferme

const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_outils.gd").T
const Lecture = preload("res://affichage/lecture.gd")
const LectureLieux = preload("res://affichage/lecture_lieux.gd")
const Geo = preload("res://geographie.gd")

const MONDE := Vector2(11400, 14700)
const TOTAL := Rect2(62, 119, 570, 735)
const LOUPE := Rect2(682, 184, 856, 456)
const PAS := [8.0, 5.0, 2.5, 1.0]
const ZONE := Rect2(-12350, -3600, 16250, 15550)   # zone de commandement (sur la carte)

var pilote
var terrain
var ici := Vector2.ZERO        # point visé, en km
var origine := Vector2.ZERO    # coin haut-gauche de la loupe, en km
var niveau := 1
var cible_ville := {}          # lieu le plus proche du point visé
var supports := []
var vue_initiale := PackedVector2Array()
var boutons := {}
var _villes := []              # [{nom, km, capitale}] des lieux connus

func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(1600, 900)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var o := get_tree().get_first_node_in_group("outils_carte")
	terrain = o.terrain if o != null else null
	if terrain == null or not terrain.geo.disponibles:
		return
	var encre := Shader.new()
	encre.code = FileAccess.get_file_as_string("res://affichage/ecrans/atlas.gdshader")
	for cadre in [TOTAL, LOUPE]:
		var page := ColorRect.new()
		page.position = cadre.position
		page.size = cadre.size
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.show_behind_parent = true
		var mat := ShaderMaterial.new()
		mat.shader = encre
		for cle in ["globale", "provinces", "proprietaires", "exploration", "grain"]:
			mat.set_shader_parameter(cle, terrain.geo.mat.get_shader_parameter(cle))
		page.material = mat
		add_child(page)
		supports.append(mat)
	supports[0].set_shader_parameter("debut", Vector2.ZERO)
	supports[0].set_shader_parameter("etendue", MONDE)
	supports[0].set_shader_parameter("unite", 20.0)
	var marge: Vector2 = terrain.MILIEU / terrain.zoom
	vue_initiale = limites(terrain.centre - marge, terrain.centre + marge)
	for n in LectureLieux.lieux_fixes():
		if n.majeur:
			var km := Geo.km(n.p)
			if terrain.geo.revele(km):
				_villes.append({"nom": n.nom, "km": km, "p": n.p, "capitale": n.capitale})
	_villes.sort_custom(func(a, b): return int(a.capitale) > int(b.capitale))
	boutons.fermer = _bouton(T.atlas_fermer, Rect2(1350, 30, 188, 45), _fermer)
	boutons.ici = _bouton(T.atlas_ici, Rect2(1253, 131, 180, 38), func(): viser(Geo.km(terrain.centre)))
	boutons.moins = _bouton("−", Rect2(1440, 131, 45, 38), echelle.bind(-1))
	boutons.plus = _bouton("+", Rect2(1493, 131, 45, 38), echelle.bind(1))
	boutons.ouvrir = _bouton(T.atlas_centrer, Rect2(1200, 777, 338, 62), rejoindre)
	H.allumer(boutons.ouvrir, true)
	viser(Geo.km(terrain.centre))

func _bouton(texte: String, r: Rect2, quoi: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	H.habiller(b, 17 if r.size.y > 50 else 15)
	b.pressed.connect(quoi)
	add_child(b)
	return b

# Contour de la vue de campagne, reprojeté sur la carte générale.
func limites(a: Vector2, b: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var coins := [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y), a]
	for j in 4:
		for i in 24:
			var repere: Vector2 = Geo.km(coins[j].lerp(coins[j + 1], i / 24.0))
			pts.append(TOTAL.position + repere.clamp(Vector2.ZERO, MONDE) / 20.0)
	pts.append(pts[0])
	return pts

func viser(p: Vector2) -> void:
	ici = p.clamp(Vector2.ZERO, MONDE - Vector2.ONE)
	cible_ville = {}
	var marge: Vector2 = LOUPE.size * PAS[niveau] * 0.5
	origine = (ici - marge).clamp(Vector2.ZERO, MONDE - 2 * marge)
	if supports.size() > 1:
		supports[1].set_shader_parameter("debut", origine)
		supports[1].set_shader_parameter("etendue", 2 * marge)
		supports[1].set_shader_parameter("unite", PAS[niveau])
	var dist := 1e9
	for n in _villes:
		var d: float = n.km.distance_to(ici)
		if d < dist and d < minf(15 * PAS[niveau], 56):
			cible_ville = n
			dist = d
	if boutons.has("ouvrir"):
		boutons.ouvrir.visible = accessible()
	queue_redraw()

func point_vise() -> Vector2:
	return ici if cible_ville.is_empty() else cible_ville.km

func accessible() -> bool:
	return terrain != null and ZONE.has_point(Geo.nord(point_vise())) and terrain.geo.revele(point_vise())

func echelle(sens: int) -> void:
	niveau = clampi(niveau + sens, 0, PAS.size() - 1)
	viser(ici)

func rejoindre() -> void:
	if not accessible():
		return
	terrain.situer(Geo.nord(point_vise()), 3.0 if not cible_ville.is_empty() else 1.35)
	_fermer()

func _fermer() -> void:
	ferme.emit()
	queue_free()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			echelle(1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if TOTAL.has_point(e.position):
				viser((e.position - TOTAL.position) * 20.0)
			elif LOUPE.has_point(e.position):
				viser(origine + (e.position - LOUPE.position) * PAS[niveau])
		accept_event()

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.keycode:
		KEY_ESCAPE, KEY_J: _fermer()
		KEY_ENTER, KEY_KP_ENTER: rejoindre()
		KEY_PLUS, KEY_KP_ADD, KEY_EQUAL: echelle(1)
		KEY_MINUS, KEY_KP_SUBTRACT: echelle(-1)
		_: return
	get_viewport().set_input_as_handled()

func _epingle(p: Vector2, r: float) -> void:
	draw_circle(p, r + 1, H.NUIT, false, 4, true)
	draw_circle(p, r, H.OR, false, 2, true)
	draw_circle(p, 2, H.IVOIRE, true, -1, true)

func _mot(p: Vector2, texte: String, corps: int, couleur: Color, police: Font) -> void:
	draw_string(police, p, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, couleur)

func _draw() -> void:
	# Les deux cadres laissent voir les cartes derrière les légendes.
	for r in [Rect2(0, 0, 62, 900), Rect2(62, 0, 570, 119), Rect2(62, 854, 570, 46), Rect2(632, 0, 50, 900),
			Rect2(682, 0, 856, 184), Rect2(682, 640, 856, 260), Rect2(1538, 0, 62, 900)]:
		draw_rect(r, H.NUIT)
	if terrain == null:
		return
	var titre := H.police("titre")
	var gras := H.police("gras")
	var texte := H.police("texte")
	for r in [TOTAL, LOUPE]:
		draw_rect(r.grow(1), H.CUIVRE, false, 1.5)
	var monde = pilote.partie.monde if pilote != null else null
	var camp := Lecture.camp_du_joueur(monde, pilote.joueur, pilote.mode) if monde != null else ""
	_mot(Vector2(62, 58), T.atlas_titre, 35, H.IVOIRE, titre)
	var sous := "%s    /    %s    /    %s" % [Lecture.nom_du_camp(monde, camp) if monde != null else "", Lecture.date(monde) if monde != null else "", T.atlas_etendue]
	_mot(Vector2(63, 92), sous.to_upper(), 14, H.OR, gras)
	_mot(Vector2(682, 56), T.atlas_sous_titre, 25, H.IVOIRE, titre)
	_mot(Vector2(682, 93), T.atlas_aide, 17, H.PALE, texte)
	draw_line(Vector2(682, 117), Vector2(1538, 117), H.TRAIT)
	_mot(Vector2(682, 158), T.atlas_loupe % ("%.1f" % PAS[niveau]).replace(".", ","), 15, H.OR, gras)
	draw_polyline(vue_initiale, Color("fffae8"), 2, true)
	draw_rect(Rect2(TOTAL.position + origine / 20.0, LOUPE.size * PAS[niveau] / 20.0), H.OR, false, 2)
	_epingle(TOTAL.position + point_vise() / 20.0, 5)
	var point: Vector2 = LOUPE.position + (point_vise() - origine) / PAS[niveau]
	var pris := [Rect2(point - Vector2(22, 22), Vector2(44, 44))]
	for n in _villes:
		if n == cible_ville:
			continue
		var p: Vector2 = LOUPE.position + (n.km - origine) / PAS[niveau]
		if not LOUPE.grow(-6).has_point(p):
			continue
		draw_circle(p, 4 if n.capitale else 2, H.NUIT, true, -1, true)
		draw_circle(p, 2.6 if n.capitale else 1.5, H.IVOIRE, true, -1, true)
		if not n.capitale and niveau < 2:
			continue
		var corps := 17 if n.capitale else 14
		var r := Rect2(p + Vector2(7, -13), Vector2(texte.get_string_size(n.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x, 24))
		if LOUPE.encloses(r) and not pris.any(func(x): return x.intersects(r)):
			pris.append(r.grow(6))
			draw_string_outline(texte, p + Vector2(7, 5), n.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, 4, H.NUIT)
			_mot(p + Vector2(7, 5), n.nom, corps, H.IVOIRE, texte)
	_epingle(point, 10)
	var rubrique: String = T.atlas_point
	if not cible_ville.is_empty():
		rubrique = cible_ville.nom
	elif not terrain.geo.revele(ici):
		rubrique = T.atlas_inexplore
	elif not accessible():
		rubrique = T.atlas_hors_zone
	_mot(Vector2(682, 693), rubrique, 27, H.IVOIRE, titre)
	var d := roundi(Geo.km(terrain.centre).distance_to(point_vise()))
	_mot(Vector2(682, 725), T.atlas_distance % str(d), 16, H.PALE, texte)
	draw_line(Vector2(682, 755), Vector2(1538, 755), H.TRAIT)
	_mot(Vector2(682, 793), T.atlas_contour, 16, H.IVOIRE, texte)
	_mot(Vector2(682, 822), T.atlas_hachures, 15, H.PALE, texte)
	if not accessible():
		_mot(Vector2(1260, 813), T.atlas_consultation, 17, H.OR, gras)
	_mot(Vector2(62, 880), T.atlas_projection, 14, H.PALE, texte)
