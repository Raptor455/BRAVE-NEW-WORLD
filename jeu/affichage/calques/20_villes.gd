extends Node2D

# Calque des villes et des lieux : villes gravées, bourgs, villages, passages,
# campements, plaques de nom, ancre des ports, couronne des capitales, écusson
# des places fortes. Le dessin est celui de l'ancien jeu (gravures.gd, bourgs180.gd,
# villes.gd, places190.gd), rebranché sur la partie : il lit le monde, ne l'écrit jamais.
# Ne redessine que si la vue, les pions ou les lieux changent.

const Lieux = preload("res://affichage/lecture_lieux.gd")
const Geo = preload("res://geographie.gd")
const Noms = preload("res://affichage/noms.gd")

const NUIT := Color("09171f")
const OR := Color("e9c184")
const IVOIRE := Color("fff0cd")
const ENCRE := Color("342319")
const ROUGE := Color("b5382a")
const TAILLE_MOTIF := {"ville": 36.0, "pont": 30.0, "bourg": 31.0, "village": 26.0, "domaine": 28.0, "nation": 52.0}
const ECRAN := Rect2(-60, 0, 1720, 960)
const PLAN_DE_VILLE := 8.0   # zoom où le plan de la ville (paysage.gd) remplace le point

var terrain
var pilote
var scene

var gravure := preload("res://gravures.gd").new()
var motifs := preload("res://bourgs180.gd").new()
var titre := SystemFont.new()
var gras := SystemFont.new()
var poses := []          # dernière disposition dessinée, voir disposer()
var _vue := []
var _revision := 0
var _images := 0
var _largeurs := {}
var _lieux := []         # lieux lus, relus seulement quand la révision ou la partie change
var _seuils := PackedFloat32Array()
var _cle_lieux = null
var _occupe := []        # rectangles des armées à l'écran, relus à chaque image
var _styles := {}

func _init() -> void:
	titre.font_names = PackedStringArray(["Georgia", "Liberation Serif", "serif"])
	gras.font_names = PackedStringArray(["Segoe UI", "DejaVu Sans"])
	gras.font_weight = 600

# Les villes se dessinent sous les pions des armées tant que ceux-ci ne sont pas
# eux-mêmes un calque (chantier AF-2, 40_armees.gd, chargé après celui-ci).
func _ready() -> void:
	var pions = _pions()
	if pions is Node and pions.get_parent() == get_parent() and pions.get_index() < get_index():
		get_parent().move_child.call_deferred(self, pions.get_index())

func _monde():
	return pilote.partie.monde if pilote != null else null

func _pions():
	return scene.get("pions") if scene != null else null

func _process(_dt: float) -> void:
	if terrain == null:
		return
	_images += 1
	if _images % 30 == 0 and _monde() != null:
		_revision = Lieux.revision(_monde())
	_occupe = occupants()
	# Arrondi à 8 px : une figurine qui glisse ne fait pas trembler les plaques à chaque image.
	var empreinte := _occupe.map(func(r: Rect2): return Rect2i((r.position / 8.0).floor(), (r.size / 8.0).ceil()))
	var vue := [terrain.centre, terrain.zoom, _revision, terrain.get("geo").revision_frontieres if terrain.get("geo") != null else 0, pilote.partie.get_instance_id() if pilote != null else 0, empreinte]
	if vue != _vue:
		_vue = vue
		queue_redraw()

# Ce que les armées occupent à l'écran (figurines, cartouches, navires) : les plaques
# des villes les évitent. Lu chez tout calque qui expose zones() (40_armees.gd), et chez
# les anciens pions de la scène tant qu'ils sont visibles.
func occupants() -> Array:
	var sources := []
	var pions = _pions()
	if pions is CanvasItem and pions.visible:
		sources.append(pions)
	if scene != null and scene.get("calques") is Array:
		for c in scene.calques:
			if c != self and is_instance_valid(c) and (not c is CanvasItem or c.visible):
				sources.append(c)
	var liste := []
	for source in sources:
		if source.has_method("zones"):
			for z in source.zones():
				if z is Rect2:
					liste.append(z)
				elif z is Dictionary:
					for k in ["carre", "boite"]:
						if z.has(k):
							liste.append(z[k])
		if source.has_method("boites_mer"):
			liste.append_array(source.boites_mer())
	return liste

# Le calque ne prend pas les clics : la fiche du lieu (chantier AF-5) demandera lieu_sous().
func clic(_position: Vector2, _droit: bool) -> bool:
	return false

# Lieu dessiné sous ce point de l'écran (son dessin ou sa plaque), "" sinon.
func lieu_sous(point: Vector2) -> String:
	for i in range(poses.size() - 1, -1, -1):
		if poses[i].plaque.has_point(point) or poses[i].dessin.has_point(point):
			return poses[i].n.id
	return ""

# Comme l'ancien jeu : un lieu dans l'inconnu (voile d'exploration) ne se dessine pas.
func _connu(p: Vector2) -> bool:
	var geo = terrain.get("geo")
	return geo == null or not geo.disponibles or geo.revele(Geo.km(p))

# Ce qui se voit à ce cadrage : [{n, p, etat, genre, dessin, plaque}], les lieux importants
# d'abord. genre : « gravure », « point » (ville trop petite à ce zoom), « plan » (de près, le
# paysage dessine le plan de la ville : rien que la plaque) ou « motif ».
# Un dessin ou une plaque qui en recouvrirait un autre est omis (plaque = Rect2()).
func disposer() -> Array:
	var z: float = terrain.zoom
	var monde = _monde()
	var pris := Noms.Obstacles.new()
	pris.append_array(Noms.INTERDITS)
	var liste := []
	var cle := [_revision, monde.get_instance_id() if monde != null else 0]
	if cle != _cle_lieux:
		_cle_lieux = cle
		_lieux = Lieux.tous(monde)
		_seuils = PackedFloat32Array(_lieux.map(Noms.seuil))
	var tous := _lieux
	for i in tous.size():
		if z < _seuils[i]:
			continue
		var n: Dictionary = tous[i]
		var p: Vector2 = terrain.ecran(n.p)
		if not ECRAN.has_point(p) or not _connu(n.p):
			continue
		var pose := {"n": n, "p": p, "etat": Lieux.etat(monde, n), "genre": "motif", "plaque": Rect2()}
		if n.forme == "gravure":
			# Comme l'ancien jeu (villes.gd) : de près, la gravure s'efface devant le plan
			# de la ville que dessine le paysage, et le point disparaît passé le zoom 8.
			var large: float = (96.0 if n.capitale else (76.0 if n.taille >= 2 else 55.0)) * smoothstep(0.82, 2.45, z)
			large *= 1.0 - smoothstep(6.0, 11.0, z)
			pose.dessin = Rect2(p - Vector2(large * 0.5, large * 0.54), Vector2(large, large * 0.682))
			pose.genre = "gravure"
			if large <= 28.0 or not pris.possible(pose.dessin.grow(-3), false):
				var r := 7.0 if n.capitale else 4.0
				pose.genre = "point" if z < PLAN_DE_VILLE else "plan"
				pose.dessin = Rect2(p - Vector2.ONE * (r + 2), Vector2.ONE * (r + 2) * 2)
			if pose.genre != "plan":
				pris.append(pose.dessin.grow(-2))
			if pose.etat.siege or pose.etat.occupe:
				pris.append(Rect2(_coin(pose) - Vector2(10, 10), Vector2(20, 22)))
		else:
			var t: float = clampf(TAILLE_MOTIF[n.forme] * sqrt(z / 6.0), 16.0, 50.0)
			pose.dessin = Rect2(p - Vector2.ONE * t * 0.46, Vector2.ONE * t * 0.92)
			if not pris.possible(pose.dessin, false):
				continue
			pris.append(pose.dessin.grow(1))
			if n.fort or pose.etat.siege or pose.etat.occupe:
				pris.append(Rect2(_coin(pose) - Vector2(10, 10), Vector2(20, 22)))
		liste.append(pose)
	# Les armées se posent sur les lieux ; les plaques, elles, évitent figurines et cartouches.
	pris.append_array(_occupe if is_inside_tree() else occupants())
	for pose in liste:
		var n: Dictionary = pose.n
		if not Noms.nom_visible(n, z):
			continue
		var c := Noms.corps(n)
		if not _largeurs.has(n.nom + str(c)):
			_largeurs[n.nom + str(c)] = ceilf(titre.get_string_size(n.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, c).x)
		var signe: bool = n.majeur and (n.port or n.capitale)
		var taille := Vector2(_largeurs[n.nom + str(c)] + (20 if n.majeur else 15) + (20 if signe else 0),
			(28 if n.capitale else 24) if n.majeur else 23)
		pose.plaque = Noms.placer(pose.p, pose.dessin, taille, pris)
	# Un point sans nom ne dit rien : on ne le garde que pour une capitale.
	# Sous le plan d'une ville, seule sa plaque reste.
	return liste.filter(_garder)

func _garder(x: Dictionary) -> bool:
	if x.genre == "gravure" or x.genre == "motif" or x.plaque.has_area() or x.n.capitale:
		return true
	# Une place assiégée ou prise garde son écusson d'alerte, même sans plaque.
	return x.genre == "plan" and (x.etat.siege or x.etat.occupe)

func _draw() -> void:
	if terrain == null:
		return
	poses = disposer()
	for pose in poses:
		var n: Dictionary = pose.n
		var p: Vector2 = pose.p
		match pose.genre:
			"gravure":
				var vue: Dictionary = n if pose.etat.pays == n.pays else n.merged({"pays": pose.etat.pays}, true)
				draw_texture_rect(gravure.ville(vue), pose.dessin, false)
			"plan":
				pass
			"point":
				var r: float = pose.dessin.size.x * 0.5 - 2.0
				draw_circle(p, r + 2.0, NUIT, true, -1, true)
				draw_circle(p, r + 1.0, OR, true, -1, true)
				draw_circle(p, r, Color("5a2f25"), true, -1, true)
				if n.capitale:
					draw_circle(p, 3.0, IVOIRE, true, -1, true)
			_:
				var t: float = pose.dessin.size.x / 0.92
				if n.forme == "nation":
					_campement(p, t)
				else:
					motifs.dessiner(self, p, n.forme, n.bien, t, false)
		_ecusson(_coin(pose), n, pose.etat, pose.genre == "gravure" or pose.genre == "plan")
	for pose in poses:
		if pose.plaque.has_area():
			_plaque(pose.n, pose.plaque)

# Plaque claire à filet brun ; celle d'une capitale est bleu nuit et or, avec sa couronne.
func _plaque(n: Dictionary, r: Rect2) -> void:
	var c := Noms.corps(n)
	var centre := r.get_center() + Vector2(0, c * 0.34)
	if not Noms.sur_plaque(n):
		_mot(centre, n.nom, c, Color("ffefc6"), 3)
		return
	_boite(r, Color("192638f4") if n.capitale else Color("f5dfabf2"), Color("e8bf73") if n.capitale else Color("60401f"))
	if not n.capitale:
		draw_line(r.position + Vector2(3, 2), Vector2(r.end.x - 3, r.position.y + 2), Color("fff5cf"), 1.0)
		draw_line(Vector2(r.position.x + 3, r.end.y - 3), r.end - Vector2(3, 3), Color("b88949"), 1.0)
	if n.majeur and (n.port or n.capitale):
		var signe: Texture2D = gravure.signe("couronne" if n.capitale else "marine")
		draw_texture_rect(signe, Rect2(r.position + Vector2(6, r.size.y * 0.5 - 8), Vector2(16, 16)), false,
			OR if n.capitale else Color("80401d"))
		centre.x += 10
	_mot(centre, n.nom, c, IVOIRE if n.capitale else Color("2a241e"))

func _boite(r: Rect2, fond: Color, bord: Color) -> void:
	var cle := [fond, bord]
	if not _styles.has(cle):
		var s := StyleBoxFlat.new()
		s.bg_color = fond
		s.border_color = bord
		s.set_border_width_all(1)
		s.set_corner_radius_all(3)
		_styles[cle] = s
	draw_style_box(_styles[cle], r)

func _mot(centre: Vector2, valeur: String, c: int, couleur: Color, filet := 0, police: Font = titre) -> void:
	var a := (centre - Vector2(police.get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, c).x * 0.5, 0)).round()
	if filet > 0:
		draw_string_outline(police, a, valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, c, filet, Color("0a1921dc"))
	draw_string(police, a, valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, c, couleur)

# Coin haut droit du dessin d'un lieu, où se pose son écusson.
func _coin(pose: Dictionary) -> Vector2:
	if pose.genre == "gravure":
		return pose.dessin.position + Vector2(pose.dessin.size.x * 0.82, pose.dessin.size.y * 0.2)
	var t: float = pose.dessin.size.x / 0.92 if pose.genre == "motif" else 26.0
	return pose.p + Vector2(t * 0.44, -t * 0.44)

# Écusson en haut à droite du lieu : place forte (créneaux d'or), siège (!), place prise (×).
# Une ville gravée montre déjà ses remparts : elle ne porte l'écusson qu'en cas d'alerte.
func _ecusson(q: Vector2, n: Dictionary, etat: Dictionary, gravee: bool) -> void:
	var alerte: bool = etat.siege or etat.occupe
	if not alerte and (gravee or not n.fort):
		return
	var bord := ROUGE if alerte else OR
	var forme := PackedVector2Array([q + Vector2(-9, -9), q + Vector2(9, -9), q + Vector2(9, 4), q + Vector2(0, 11),
		q + Vector2(-9, 4), q + Vector2(-9, -9)])
	draw_colored_polygon(forme, Color("d9482f") if alerte else ENCRE)
	draw_polyline(forme, bord, 1.6, true)
	if alerte:
		_mot(q + Vector2(0, 5), "!" if etat.siege else "×", 15, Color.WHITE, 0, gras)
		return
	draw_rect(Rect2(q + Vector2(-5, -2), Vector2(10, 7)), bord)
	for x in [-5, -1, 3]:
		draw_rect(Rect2(q + Vector2(x, -5), Vector2(2, 4)), bord)
	draw_rect(Rect2(q + Vector2(-1, 1), Vector2(2, 4)), ENCRE)

# Village amérindien : deux maisons longues derrière leur palissade.
func _campement(p: Vector2, t: float) -> void:
	draw_set_transform(p, 0.0, Vector2.ONE * t / 48.0)
	for x in [-9.0, 8.0]:
		var maison := PackedVector2Array([Vector2(x - 9, 8), Vector2(x - 9, -1), Vector2(x - 5, -8), Vector2(x + 5, -8),
			Vector2(x + 9, -1), Vector2(x + 9, 8), Vector2(x - 9, 8)])
		draw_colored_polygon(maison, Color("e8c88a"))
		draw_polyline(maison, Color("402b25"), 2.0, true)
		draw_rect(Rect2(x - 2, 1, 4, 7), Color("402b25"))
	for i in 9:
		var x := -20.0 + i * 5.0
		draw_line(Vector2(x, 13), Vector2(x, 5 - absf(x) * 0.12), Color("6b4a2e"), 2.4, true)
	draw_set_transform(Vector2.ZERO)
