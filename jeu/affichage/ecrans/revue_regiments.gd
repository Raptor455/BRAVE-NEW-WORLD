extends Control

# Tableau des régiments d'une armée, dessiné comme l'ancienne revue (jeu/revue.gd,
# tableau) : la part de chaque corps en bandeau, puis un rang par régiment avec
# son numéro, sa figurine en uniforme, son nom et son effectif sur le plein.
# Reçoit « valeurs » = lecture_revue.revue().

const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_revue.gd").T
const COULEURS := {"pied": Color("f7d999"), "cheval": Color("9bdec6"), "artillerie": Color("dba3a1")}
const TETE := 92.0
const RANG := 58.0

var valeurs := {}
static var _planches := {}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS

func _ready() -> void:
	custom_minimum_size = Vector2(0, TETE + RANG * valeurs.get("rangs", []).size() + 4)

func _draw() -> void:
	var gras := H.police("gras")
	var titre := H.police("titre")
	var total := maxf(1.0, float(valeurs.get("total", 0)))
	var corps: Dictionary = valeurs.get("corps", {})
	# Bandeau de l'effectif, comme « Effectif de l'armée » de l'ancienne revue.
	draw_string(gras, Vector2(4, 16), T.effectif, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, H.OR)
	var x := 4.0
	var large := size.x - 8
	for f in ["pied", "cheval", "artillerie"]:
		var l := large * float(corps.get(f, 0)) / total
		if l > 0:
			draw_rect(Rect2(x, 24, l, 9), COULEURS[f])
			x += l
	for i in 3:
		var f: String = ["pied", "cheval", "artillerie"][i]
		var ax := 8.0 + i * (large / 3.0)
		H.losange(self, Vector2(ax, 50), COULEURS[f], 4)
		draw_string(gras, Vector2(ax + 10, 55), T.familles[f], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, H.PALE)
		draw_string(titre, Vector2(ax + 10, 78), _nombre(corps.get(f, 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, H.IVOIRE)
	var rangs: Array = valeurs.get("rangs", [])
	for i in rangs.size():
		var r: Dictionary = rangs[i]
		var b := Rect2(0, TETE + i * RANG, size.x, RANG - 5)
		draw_style_box(H.boite(H.CASE, H.TRAIT, 4), b)
		var y := b.position.y
		draw_string(gras, Vector2(8, y + 31), "%02d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, H.OR)
		_figurine(r, Vector2(54, y + 49), 60.0)
		draw_string(titre, Vector2(86, y + 32), r.nom, HORIZONTAL_ALIGNMENT_LEFT, size.x - 200, 17, H.IVOIRE)
		var hx := size.x - 100
		draw_string(gras, Vector2(hx, y + 26), _nombre(r.hommes), HORIZONTAL_ALIGNMENT_RIGHT, 88, 15, H.IVOIRE)
		draw_line(Vector2(hx + 18, y + 37), Vector2(hx + 88, y + 37), H.NUIT, 3)
		draw_line(Vector2(hx + 18, y + 37), Vector2(hx + 18 + 70 * clampf(float(r.hommes) / maxf(1, r.plein), 0, 1), y + 37), COULEURS[r.famille], 3)

# Figurine au repos (dernière pose de la planche) ; l'artillerie en petit canon.
func _figurine(r: Dictionary, pos: Vector2, largeur: float) -> void:
	draw_set_transform(pos, 0, Vector2(1, 0.3))
	draw_circle(Vector2(0, 2), 15, Color("26170990"), true, -1, true)
	draw_set_transform(Vector2.ZERO)
	var im := planche(str(valeurs.get("prefixe", "")) + str(r.planche)) if r.planche != "" else null
	if im != null:
		draw_texture_rect_region(im, Rect2(pos.x - largeur * 0.5, pos.y - largeur * 0.9, largeur, largeur), Rect2(16 * 160, 0, 160, 160))
	else:
		draw_line(pos + Vector2(-14, -6), pos + Vector2(12, -14), Color("3b3127"), 5, true)
		draw_circle(pos + Vector2(-6, -2), 6, Color("7a5a35"), false, 2.5, true)
		draw_circle(pos + Vector2(6, -2), 6, Color("7a5a35"), false, 2.5, true)

static func planche(cle: String) -> Texture2D:
	if not _planches.has(cle):
		var im := Image.new()
		var octets := FileAccess.get_file_as_bytes("res://art_militaire/%s.png" % cle)
		_planches[cle] = ImageTexture.create_from_image(im) if not octets.is_empty() and im.load_png_from_buffer(octets) == OK else null
	return _planches[cle]

static func _nombre(v) -> String:
	return preload("res://affichage/interface.gd").nombre(v)
