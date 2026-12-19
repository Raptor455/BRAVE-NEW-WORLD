extends Control

# Planche de l'amirauté (V250, marine.gd fiche et voiles.gd panorama) : la rade peinte
# avec jusqu'à cinq navires gravés (les flûtes ventrues), l'insigne à la rose des vents,
# le nom, où est la flotte, sa composition, puis trois cases : allure, eau et vivres
# avec leurs jauges. Reçoit « valeurs » = fiche_flotte.planche().

const H = preload("res://affichage/theme.gd")
const TM = preload("res://affichage/textes_mer.gd").T
const TURQUOISE := Color("7fe3d6")
const SABLE := Color("e8cf98")
const ENCRE := Color("10232c")
const BLEU := Color("254883")
const LARGE := 400.0
const HAUT := 132.0
const POSES := [[194, 116, 144], [80, 99, 96], [323, 103, 84], [377, 84, 44], [124, 82, 39]]

var valeurs := {}
static var _gravure = null
static var _voiles = null

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS

func _ready() -> void:
	custom_minimum_size = Vector2(0, 0)
	resized.connect(_hauteur)
	_hauteur()

func _hauteur() -> void:
	var k := _echelle()
	custom_minimum_size.y = HAUT * k + 190

func _echelle() -> float:
	return clampf((size.x if size.x > 0 else LARGE) / LARGE, 0.6, 1.4)

func _draw() -> void:
	if _gravure == null:
		_gravure = preload("res://gravures.gd").new()
		_voiles = preload("res://voiles.gd").new()
	var k := _echelle()
	var gras := H.police("gras")
	var titre := H.police("titre")
	# La rade et les navires.
	draw_texture_rect(_voiles.rade(_gravure), Rect2(0, 0, size.x, HAUT * k), false)
	var n := int(valeurs.get("nombre", 0))
	var flutes := int(valeurs.get("flutes", 0))
	var couleur: Color = valeurs.get("couleur", BLEU)
	for i in range(mini(5, n) - 1, -1, -1):
		var pose: Array = POSES[i]
		var t: float = pose[2] * k
		var p := Vector2(pose[0], pose[1]) * k
		var charge := i >= n - flutes
		draw_texture_rect(_voiles.batiment(_gravure, couleur, charge), Rect2(p - Vector2(0.5, 0.75) * t, Vector2(t, 0.75 * t)), false)
	draw_line(Vector2(0, 0), Vector2(size.x, 0), H.CUIVRE, 1.0)
	draw_line(Vector2(0, HAUT * k), Vector2(size.x, HAUT * k), H.CUIVRE, 1.0)
	# Insigne et identité.
	var y := HAUT * k + 14
	var c := Vector2(36, y + 34)
	_insigne(c, couleur)
	draw_string(titre, Vector2(84, y + 22), str(valeurs.get("nom", "")), HORIZONTAL_ALIGNMENT_LEFT, size.x - 90, 21, H.IVOIRE)
	draw_string(gras, Vector2(84, y + 46), str(valeurs.get("ou", "")), HORIZONTAL_ALIGNMENT_LEFT, size.x - 90, 14, TURQUOISE)
	draw_string(gras, Vector2(84, y + 68), str(valeurs.get("composition", "")), HORIZONTAL_ALIGNMENT_LEFT, size.x - 90, 14, H.PALE)
	# Trois cases : allure, eau, vivres.
	var b := Rect2(0, y + 84, size.x, 80)
	draw_rect(b, ENCRE)
	draw_rect(b, H.TRAIT, false, 1.0)
	var w := b.size.x / 3.0
	for i in [1, 2]:
		draw_line(Vector2(w * i, b.position.y + 12), Vector2(w * i, b.end.y - 12), H.TRAIT)
	draw_string(gras, Vector2(12, b.position.y + 24), TM.allure_titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, H.PALE)
	draw_string(gras, Vector2(12, b.position.y + 54), TM.allure % int(valeurs.get("allure", 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, H.IVOIRE)
	_reserve(Vector2(w + 12, b.position.y + 24), w - 24, TM.eau_titre, float(valeurs.get("eau", 0)), 8, TURQUOISE)
	_reserve(Vector2(2 * w + 12, b.position.y + 24), w - 24, TM.vivres_titre, float(valeurs.get("vivres", 0)), 20, SABLE)

func _reserve(p: Vector2, large: float, nom: String, jours: float, plein: int, couleur: Color) -> void:
	var gras := H.police("gras")
	var n := maxi(0, floori(jours))
	draw_string(gras, p, nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, H.PALE)
	draw_string(gras, p + Vector2(0, 30), TM.jours % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, H.IVOIRE if n > 0 else H.ALERTE)
	var w := large / plein
	for i in plein:
		draw_rect(Rect2(p.x + i * w, p.y + 40, w - 1, 5), couleur if i < n else Color("38505a"))

func _insigne(p: Vector2, couleur: Color) -> void:
	draw_circle(p, 33, ENCRE)
	draw_arc(p, 33, 0, TAU, 72, H.CUIVRE, 1.3, true)
	draw_arc(p, 28, 0, TAU, 72, Color("32606c"), 1.0, true)
	for i in 16:
		var axe := Vector2.from_angle(TAU * i / 16.0)
		draw_line(p + axe * 28, p + axe * (36 if i % 4 == 0 else 32), SABLE if i % 4 == 0 else H.CUIVRE, 1.5, true)
	var t := 0.84 * 64.0
	draw_texture_rect(_voiles.batiment(_gravure, couleur, false), Rect2(p + Vector2(-t * 0.5, -t * 0.55), Vector2(t, t * 0.75)), false)
