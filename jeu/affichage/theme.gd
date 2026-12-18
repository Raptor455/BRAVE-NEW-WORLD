extends RefCounted

# Habillage commun de la partie : le cabinet bleu nuit et or de l'ancien jeu
# (couleurs, cadres et polices de etat_major.gd, signes et écu de gravures.gd).
# Tout ce qui s'affiche par-dessus la carte prend ses couleurs, ses cadres et
# ses polices ici, pour que barre, fenêtres et infobulles aient la même allure.

const Gravures = preload("res://gravures.gd")

const NUIT := Color("09171f")
const BARRE := Color("0b1b27")
const ARDOISE := Color("0d202afa")
const CASE := Color("142a37")
const PLAQUE := Color("172f3d")
const MER := Color("264b52")
const OR := Color("e9c184")
const IVOIRE := Color("fff0cd")
const CUIVRE := Color("ac8857")
const PALE := Color("bfd1cc")
const TRAIT := Color("b294635c")
const ALERTE := Color("f0907c")

const ECU := "M5 12Q23 14 32 5Q41 14 59 12L57 43Q56 60 32 69Q8 60 7 43Z"
const ECU_DEDANS := "M9 16Q24 17 32 10Q40 17 55 16L53 43Q52 57 32 65Q12 57 11 43Z"
# Signes propres à la nouvelle barre, dans le trait de ceux de gravures.gd.
const SIGNES := {
	"pause": "M8 5V19M16 5V19",
	"plus": "M12 4V20M4 12H20",
	"moins": "M4 12H20",
}

static var _gravure: RefCounted
static var _polices := {}
static var _styles := {}
static var _theme: Theme

static func gravure() -> RefCounted:
	if _gravure == null:
		_gravure = Gravures.new()
	return _gravure

# « titre » (serif), « italique » (cartouches), « texte » et « gras ».
static func police(nom: String) -> Font:
	if not _polices.has(nom):
		var p := SystemFont.new()
		if nom in ["titre", "italique"]:
			p.font_names = PackedStringArray(["Georgia", "Liberation Serif", "serif"])
			p.font_italic = nom == "italique"
		else:
			p.font_names = PackedStringArray(["Segoe UI", "DejaVu Sans"])
			p.font_weight = 600 if nom == "gras" else 400
		_polices[nom] = p
	return _polices[nom]

static func boite(fond: Color, bord: Color, rayon := 4, ombre := false, epais := 1) -> StyleBoxFlat:
	var cle := [fond, bord, rayon, ombre, epais]
	if not _styles.has(cle):
		var s := StyleBoxFlat.new()
		s.bg_color = fond
		s.border_color = bord
		s.set_border_width_all(epais)
		s.set_corner_radius_all(rayon)
		s.content_margin_left = 8
		s.content_margin_right = 8
		if ombre:
			s.shadow_color = Color("02090d70")
			s.shadow_size = 9
			s.shadow_offset = Vector2(0, 3)
		_styles[cle] = s
	return _styles[cle]

# Signe au trait (blanc, à teinter) : ceux de l'ancien jeu, plus ceux de la barre.
static func signe(cle: String) -> Texture2D:
	var g := gravure()
	if g.images.has(cle) or Gravures.SIGNES.has(cle):
		return g.signe(cle)
	if not SIGNES.has(cle):
		return null
	return g.planche(cle, 24, 24, '<path d="%s" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>' % SIGNES[cle])

# Écu aux couleurs d'un camp (fond et filet), dans la forme de l'écu de France.
static func ecu(fond: Color, filet: Color) -> Texture2D:
	var cle := "ecu_%s_%s" % [fond.to_html(false), filet.to_html(false)]
	var g := gravure()
	if g.images.has(cle):
		return g.images[cle]
	return g.planche(cle, 64, 72, '<path fill="#162539" stroke="#d9ac61" stroke-width="2" d="%s"/><path fill="#%s" stroke="#%s" stroke-width="3" d="%s"/><path fill="#00000030" d="M32 11Q40 17 54 17L52 43Q51 56 32 64Z"/>' % [ECU, fond.to_html(false), filet.to_html(false), ECU_DEDANS])

# Écus des cinq puissances jouables, dessinés comme dans la V250 (depart.gd) ;
# les autres camps reçoivent un écu neutre.
static func blason(cle: String) -> Texture2D:
	var g = gravure()
	if cle == "fra":
		return g.ecu()
	var id := "ecu79_" + cle
	if g.images.has(id):
		return g.images[id]
	var motif := ""
	var fond := "#a13630"
	match cle:
		"ang":
			fond = "#f9ead0"
			motif = '<path stroke="#ac222b" stroke-width="10" d="M32 12V62M10 33H54"/>'
		"esp":
			motif = '<path fill="#fed17a" d="M17 47V26H21V21H25V26H29V17H35V26H39V21H43V26H47V47Z"/><path fill="#7f2527" d="M27 47V39A5 5 0 0 1 37 39V47Z"/>'
		"hol":
			fond = "#da7a34"
			motif = '<path fill="#fff2cb" d="M9 28H55V42H9Z"/><path fill="#224483" d="M10 42H54Q52 56 32 65Q12 56 10 42"/>'
		"por":
			fond = "#f8e9c9"
			motif = '<path fill="none" stroke="#ab282c" stroke-width="5" d="M12 19Q24 19 32 13Q40 19 52 19L50 42Q49 54 32 62Q15 54 14 42Z"/>'
			for p in ["32 24", "22 35", "32 35", "42 35", "32 46"]:
				motif += '<path transform="translate(' + p + ')" fill="#163d79" d="M-4 -5H4V1Q4 4 0 5Q-4 4 -4 1Z"/>'
	var corps := '<path fill="#102536" stroke="#edbd75" stroke-width="2" d="M5 12Q23 14 32 5Q41 14 59 12L57 43Q56 60 32 69Q8 60 7 43Z"/>'
	corps += '<path fill="' + fond + '" stroke="#f7dc99" d="M9 16Q24 17 32 10Q40 17 55 16L53 43Q52 57 32 65Q12 57 11 43Z"/>'
	return g.planche(id, 64, 72, corps + motif)

static func boussole() -> Texture2D:
	return gravure().boussole()

static func losange(sur: CanvasItem, p: Vector2, ton := OR, r := 3.0) -> void:
	sur.draw_colored_polygon(PackedVector2Array([p + Vector2.UP * r, p + Vector2.RIGHT * r, p + Vector2.DOWN * r, p + Vector2.LEFT * r]), ton)

# Trait fin avec un losange au milieu, sous un titre.
static func filet(sur: CanvasItem, a: Vector2, longueur: float) -> void:
	sur.draw_line(a, a + Vector2(longueur, 0), Color("cb9b566e"))
	losange(sur, a + Vector2(longueur * 0.5, 0), CUIVRE, 2.5)

# Cadre des panneaux : fond ardoise, double filet, un rivet d'or à chaque coin.
static func ecrin(sur: CanvasItem, r: Rect2, ombre := true) -> void:
	sur.draw_style_box(boite(ARDOISE, Color("bd975b"), 7, ombre), r)
	sur.draw_style_box(boite(Color.TRANSPARENT, Color("b68b4e52"), 4), r.grow(-4))
	for x in [r.position.x + 7, r.end.x - 7]:
		for y in [r.position.y + 7, r.end.y - 7]:
			losange(sur, Vector2(x, y), OR, 2.6)

# Donne à un bouton l'allure du cabinet. « signe_cle » pose un signe à gauche du texte.
static func habiller(b: Button, taille := 15, signe_cle := "") -> void:
	b.add_theme_font_override("font", police("gras"))
	b.add_theme_font_size_override("font_size", taille)
	b.add_theme_stylebox_override("hover", boite(MER, CUIVRE))
	b.add_theme_stylebox_override("pressed", boite(OR, OR))
	b.add_theme_stylebox_override("disabled", boite(Color(CASE, 0.55), Color(TRAIT, 0.2)))
	b.add_theme_color_override("font_hover_color", IVOIRE)
	b.add_theme_color_override("font_pressed_color", NUIT)
	b.add_theme_color_override("font_disabled_color", Color(IVOIRE, 0.38))
	b.add_theme_color_override("icon_hover_color", OR)
	b.add_theme_color_override("icon_pressed_color", NUIT)
	b.add_theme_color_override("icon_disabled_color", Color(OR, 0.35))
	if signe_cle != "":
		b.icon = signe(signe_cle)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", taille + 4)
	allumer(b, false)

# Bouton allumé (onglet ouvert, pause en cours) : plein or, texte nuit.
static func allumer(b: Button, actif: bool) -> void:
	b.add_theme_stylebox_override("normal", boite(OR, OR) if actif else boite(CASE, TRAIT))
	b.add_theme_color_override("font_color", NUIT if actif else IVOIRE)
	b.add_theme_color_override("icon_normal_color", NUIT if actif else OR)

# Thème par défaut posé sur la fenêtre du jeu : police, infobulles, champs et
# menus déroulants prennent l'habillage sans que chaque écran le redise.
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = police("texte")
	t.default_font_size = 16
	t.set_stylebox("panel", "TooltipPanel", boite(NUIT, CUIVRE, 4, true))
	t.set_color("font_color", "TooltipLabel", IVOIRE)
	t.set_font_size("font_size", "TooltipLabel", 14)
	for genre in ["Button", "OptionButton"]:
		t.set_stylebox("normal", genre, boite(CASE, TRAIT))
		t.set_stylebox("hover", genre, boite(MER, CUIVRE))
		t.set_stylebox("pressed", genre, boite(OR, OR))
		t.set_stylebox("disabled", genre, boite(Color(CASE, 0.55), Color(TRAIT, 0.2)))
		t.set_stylebox("focus", genre, StyleBoxEmpty.new())
		t.set_color("font_color", genre, IVOIRE)
		t.set_color("font_hover_color", genre, IVOIRE)
		t.set_color("font_pressed_color", genre, NUIT)
	t.set_stylebox("normal", "LineEdit", boite(NUIT, TRAIT))
	t.set_stylebox("focus", "LineEdit", boite(NUIT, OR))
	t.set_color("font_color", "LineEdit", IVOIRE)
	t.set_color("caret_color", "LineEdit", OR)
	t.set_stylebox("panel", "PopupMenu", boite(Color(ARDOISE, 1.0), CUIVRE, 4, true))
	t.set_stylebox("hover", "PopupMenu", boite(MER, MER, 2))
	t.set_color("font_color", "PopupMenu", IVOIRE)
	t.set_color("font_hover_color", "PopupMenu", OR)
	_theme = t
	return t
