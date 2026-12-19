extends Node2D

# Ambiance de la carte, reprise de l'ancien jeu :
# - voile d'exploration : la terra incognita reste sombre tant qu'aucune armée,
#   flotte ou place du joueur ne l'a reconnue (geographie.gd, domaine exploration) ;
# - champ de vision : hors de la vue des armées, flottes et villes amies, la carte
#   s'assombrit légèrement (voile de terrain.gd, sources de l'ancien bloc 018) ;
# - pluie sous les tempêtes, de près (etat_major.gd, pluie) ;
# - chariots de vivres en route vers les armées (etat_major.gd, chariots).
# Le calque lit l'état (lecture_ambiance.gd) et ne l'écrit jamais.

const L = preload("res://affichage/lecture_ambiance.gd")
const Lecture = preload("res://affichage/lecture.gd")
const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes.gd").T
const EXPLORATION := "res://donnees/exploration.png"
const LARGEUR := 570
const ZOOM_PLUIE := 8.0
const ZOOM_RATIONS := 1.4
const ECRAN := Rect2(20, 60, 1560, 780)

var terrain
var pilote
var scene
var camps: Array = []
var chariots: Array = []
var tempetes: Array = []
var gouttes := []
var _base: Image          # carte connue en 1607, sans les reconnaissances
var _connu: Image          # carte connue affichée : la base et les cases reconnues
var _posees := {}          # camp -> nombre de cases déjà posées sur _connu
var _camps_voile := []
var _pas := -1
var _lieux: Array = []
var _jour_lieux := -1
var _camps_lieux := []
var _sources := 0         # empreinte des sources de vision posées
var _spot: Texture2D
var _taches: Array = []
var _lu := -1000
var _vue := []
var _temps := 0.0

func _ready() -> void:
	var brise := RandomNumberGenerator.new()
	brise.seed = 16070301
	for i in 820:
		gouttes.append(Vector3(brise.randf() * 1630, brise.randf() * 930, brise.randf_range(0.6, 1.15)))
	if terrain == null or not terrain.geo.disponibles:
		return
	var octets := FileAccess.get_file_as_bytes(EXPLORATION)
	var im := Image.new()
	if not octets.is_empty() and im.load_png_from_buffer(octets) == OK:
		im.convert(Image.FORMAT_RGBA8)
		_base = im
	terrain.voile.visible = true
	var g := GradientTexture2D.new()
	g.width = 128
	g.height = 128
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0.0, 1.0 / L.BANDE, 1.0])
	g.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
	_spot = g

func _process(dt: float) -> void:
	if terrain == null or pilote == null:
		return
	var monde = pilote.partie.monde
	var t := Time.get_ticks_msec()
	# L'état ne change qu'à un nouveau pas : relire au plus quatre fois par seconde.
	if monde.tick != _pas and t >= _lu + 250:
		_lu = t
		_pas = monde.tick
		camps = L.camps_amis(monde, Lecture.camp_du_joueur(monde, pilote.joueur, pilote.mode))
		chariots = L.chariots(monde, camps)
		tempetes = Lecture.tempetes(monde)
		_voile(monde)
	var coule: bool = not pilote.horloge.en_pause
	if coule:
		_temps += dt
	var vue := [terrain.centre, terrain.zoom, chariots.map(func(c): return c.p)]
	if vue != _vue or (coule and _pluie_visible()):
		_vue = vue
		queue_redraw()

# Pose sur la carte ce que le joueur connaît et ce qu'il voit.
func _voile(monde) -> void:
	if _spot == null:
		return
	# Sans camp (spectateur), ni voile ni vision : la carte entière.
	terrain.voile.visible = not camps.is_empty()
	if _base != null and not camps.is_empty():
		_exploration(monde)
	# Les places ne changent de maître qu'au jour le jour : les relire une fois par jour.
	# (les patrouilles levées ou rappelées comptent aussi : garnison.gd)
	var jour := hash([floori(L.Temps.jour(monde)), monde.etat["troupes"].get("patrouilles", {})])
	if jour != _jour_lieux or camps != _camps_lieux:
		_jour_lieux = jour
		_camps_lieux = camps.duplicate()
		_lieux = L.sources_lieux(monde, camps)
	var liste := L.sources_mobiles(monde, camps) + _lieux
	var empreinte := hash(liste)
	if empreinte == _sources:
		return
	_sources = empreinte
	for i in liste.size():
		if i >= _taches.size():
			var s := Sprite2D.new()
			s.texture = _spot
			terrain.masque.add_child(s)
			_taches.append(s)
		_taches[i].visible = true
		_taches[i].position = liste[i].p
		_taches[i].scale = Vector2.ONE * (2.0 * liste[i].R / 128.0)
	for i in range(liste.size(), _taches.size()):
		_taches[i].visible = false
	terrain.placer_vision()

# Ne pose sur l'image que les cases nouvelles ; tout refaire si les camps changent.
func _exploration(monde) -> void:
	if camps != _camps_voile:
		_camps_voile = camps.duplicate()
		_connu = _base.duplicate()
		_posees = {}
	var neuves := false
	for c in camps:
		var cases: Dictionary = L.Exploration.cases(monde, c)
		var avant: int = _posees.get(c, 0)
		if cases.size() == avant:
			continue
		for k in cases.keys().slice(avant):
			var n := int(k)
			if n / LARGEUR < _connu.get_height():
				_connu.set_pixel(n % LARGEUR, n / LARGEUR, Color(1, 1, 1, 1))
		_posees[c] = cases.size()
		neuves = true
	if neuves or terrain.geo.connu != _connu:
		terrain.geo.connu = _connu
		terrain.geo.revision_frontieres += 1
		terrain.geo.texture("exploration", _connu)

# Une tempête à l'écran, assez près pour voir la pluie.
func _pluie_visible() -> bool:
	if terrain.zoom < ZOOM_PLUIE:
		return false
	for orage in tempetes:
		if terrain.ecran(orage.p).distance_to(terrain.MILIEU) <= orage.r * terrain.zoom + 980:
			return true
	return false

func _draw() -> void:
	if terrain == null:
		return
	_pluie()
	_chariots()

# Averses sous les tempêtes, de près seulement.
func _pluie() -> void:
	if terrain.zoom < ZOOM_PLUIE:
		return
	for orage in tempetes:
		var p: Vector2 = terrain.ecran(orage.p)
		var r: float = orage.r * terrain.zoom
		if p.distance_to(terrain.MILIEU) > r + 980:
			continue
		for goutte in gouttes:
			var t: float = _temps * goutte.z
			var q := Vector2(fposmod(goutte.x - 280 * t, 1630), fposmod(goutte.y + 870 * t, 930))
			if q.distance_to(p) < r:
				draw_line(q, q + Vector2(-4, 13) * goutte.z, Color("d5ecfa50"), 1, true)

# Chariots de vivres : la bâche, les deux roues cerclées d'or, les rations de près.
func _chariots() -> void:
	for c in chariots:
		var p: Vector2 = terrain.ecran(c.p)
		if not ECRAN.has_point(p):
			continue
		draw_set_transform(p, 0, Vector2.ONE * clampf(terrain.zoom, 0.68, 1.35))
		draw_circle(Vector2.ZERO, 15, Color("081b24cc"))
		draw_rect(Rect2(-11, -7, 22, 11), Color("a96b3b"))
		draw_rect(Rect2(-10, -9, 20, 8), H.IVOIRE)
		for x in [-7, 7]:
			draw_line(Vector2(x, -9), Vector2(x, -1), H.CUIVRE, 2)
			draw_circle(Vector2(x, 5), 5, H.NUIT)
			draw_arc(Vector2(x, 5), 4, 0, TAU, 14, H.OR, 1.5, true)
		draw_set_transform(Vector2.ZERO)
		if terrain.zoom >= ZOOM_RATIONS:
			var texte: String = T.chariot_vivres % c.rations
			var police := H.police("gras")
			var a := (p + Vector2(-police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x / 2, -24)).round()
			draw_string_outline(police, a, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color("0a1921dc"))
			draw_string(police, a, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, H.IVOIRE)
