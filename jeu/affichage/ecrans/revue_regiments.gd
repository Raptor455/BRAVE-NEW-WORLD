extends Control

# Tableau des régiments d'une armée, dessiné comme l'ancienne revue (jeu/revue.gd,
# tableau) : la part de chaque corps en bandeau, puis un rang par régiment avec
# son numéro, sa figurine en uniforme, son nom et son effectif sur le plein.
# Reçoit « valeurs » = lecture_revue.revue(), plus fatigue et km_jour si la fiche
# d'armée les donne (jauge à repère 70, allure de chaque régiment). Comme
# revue.gd:24-131 : un clic sur un corps (ou Tab, Maj+Tab) filtre les rangs, un
# clic sur un rang (ou ↑ ↓) le fait défiler en parade, grande figurine en tête.

const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_revue.gd").T
const COULEURS := {"pied": Color("f7d999"), "cheval": Color("9bdec6"), "artillerie": Color("dba3a1")}
const TETE := 92.0
const RANG := 58.0
const PARADE := 128.0
const JAUGE := 50.0
const CORPS := ["", "pied", "cheval", "artillerie"]

var valeurs := {}
static var _planches := {}
# Filtre et rang en parade : gardés d'une relecture à l'autre (la fenêtre refait ce nœud).
static var vue := {"filtre": "", "choisi": -1}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	_mesurer()

func _mesurer() -> void:
	custom_minimum_size = Vector2(0, _haut() + RANG * montres().size() + (PARADE - RANG if _choisi() >= 0 else 0.0) + 4)

func _haut() -> float:
	return TETE + (JAUGE if valeurs.has("fatigue") else 0.0)

# Indices des rangs montrés, selon le corps choisi.
func montres() -> Array:
	var rangs: Array = valeurs.get("rangs", [])
	return range(rangs.size()).filter(func(i): return vue.filtre == "" or rangs[i].famille == vue.filtre)

func _choisi() -> int:
	return int(vue.choisi) if int(vue.choisi) in montres() else -1

func filtrer(pas: int) -> void:
	vue.filtre = CORPS[posmod(CORPS.find(vue.filtre) + pas, CORPS.size())]
	_changer()

func parcourir(pas: int) -> void:
	var m := montres()
	if not m.is_empty():
		vue.choisi = m[clampi(m.find(_choisi()) + pas if _choisi() >= 0 else 0, 0, m.size() - 1)]
	_changer()

func _changer() -> void:
	_mesurer()
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed):
		return
	match e.button_index:
		MOUSE_BUTTON_WHEEL_UP: parcourir(-1)
		MOUSE_BUTTON_WHEEL_DOWN: parcourir(1)
		MOUSE_BUTTON_LEFT: cliquer(e.position)
		_: return
	accept_event()

# Clic dans la tête : le corps visé (le même une seconde fois : tous) ; sur un rang : la parade.
func cliquer(p: Vector2) -> void:
	if p.y < TETE:
		var f: String = CORPS[1 + clampi(int(p.x / (size.x / 3.0)), 0, 2)]
		vue.filtre = "" if vue.filtre == f else f
	else:
		var y := _haut()
		for i in montres():
			var h: float = PARADE if i == _choisi() else RANG
			if p.y >= y and p.y < y + h:
				vue.choisi = -1 if i == _choisi() else i
				break
			y += h
	_changer()

func _unhandled_key_input(e: InputEvent) -> void:
	if not (is_visible_in_tree() and e.pressed):
		return
	match e.keycode:
		KEY_TAB: filtrer(-1 if e.shift_pressed else 1)
		KEY_UP, KEY_PAGEUP: parcourir(-1)
		KEY_DOWN, KEY_PAGEDOWN: parcourir(1)
		_: return
	get_viewport().set_input_as_handled()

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
		if vue.filtre == f:
			draw_style_box(H.boite(H.CASE, H.OR, 4), Rect2(ax - 6, 38, large / 3.0 - 6, 48))
		H.losange(self, Vector2(ax, 50), COULEURS[f], 4)
		draw_string(gras, Vector2(ax + 10, 55), T.familles[f], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, H.OR if vue.filtre == f else H.PALE)
		draw_string(titre, Vector2(ax + 10, 78), _nombre(corps.get(f, 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, H.IVOIRE)
	if valeurs.has("fatigue"):
		_jauge(gras, float(valeurs.fatigue))
	var rangs: Array = valeurs.get("rangs", [])
	var kmj: Array = valeurs.get("km_jour", [])
	var y := _haut()
	for i in montres():
		var r: Dictionary = rangs[i]
		var parade: bool = i == _choisi()
		var b := Rect2(0, y, size.x, (PARADE if parade else RANG) - 5)
		draw_style_box(H.boite(H.CASE, H.OR if parade else H.TRAIT, 4), b)
		draw_string(gras, Vector2(8, y + 31), "%02d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, H.OR)
		var nx := 140.0 if parade else 86.0
		_figurine(r, Vector2(80 if parade else 54, y + (114 if parade else 49)), 120.0 if parade else 60.0)
		draw_string(titre, Vector2(nx, y + 32), r.nom, HORIZONTAL_ALIGNMENT_LEFT, size.x - nx - 114, 21 if parade else 17, H.IVOIRE)
		if i < kmj.size():
			draw_string(gras, Vector2(nx, y + 49), T.km_j % int(kmj[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, H.PALE)
		if parade:
			draw_string(gras, Vector2(nx, y + 76), T.parade % [r.hommes, r.plein], HORIZONTAL_ALIGNMENT_LEFT, size.x - nx - 10, 14, H.IVOIRE)
		var hx := size.x - 100
		draw_string(gras, Vector2(hx, y + 26), _nombre(r.hommes), HORIZONTAL_ALIGNMENT_RIGHT, 88, 15, H.IVOIRE)
		draw_line(Vector2(hx + 18, y + 37), Vector2(hx + 88, y + 37), H.NUIT, 3)
		draw_line(Vector2(hx + 18, y + 37), Vector2(hx + 18 + 70 * clampf(float(r.hommes) / maxf(1, r.plein), 0, 1), y + 37), COULEURS[r.famille], 3)
		y += PARADE if parade else RANG

# Jauge de fatigue avec son repère à 70 (revue.gd:217-226).
func _jauge(gras: Font, f: float) -> void:
	var y := TETE + 4
	var ton := Color("ffae8c") if f > 70 else (H.OR if f >= 45 else Color("ace7c8"))
	draw_string(gras, Vector2(4, y + 10), T.fatigue, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, H.OR)
	draw_string(gras, Vector2(size.x - 4, y + 10), "%d / 100" % int(f), HORIZONTAL_ALIGNMENT_RIGHT, -1, 13, ton)
	var r := Rect2(4, y + 17, size.x - 8, 7)
	draw_rect(r, H.NUIT)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(f / 100.0, 0, 1), r.size.y)), ton)
	var x70 := r.position.x + r.size.x * 0.7
	draw_line(Vector2(x70, r.position.y - 3), Vector2(x70, r.end.y + 3), H.IVOIRE, 2)
	draw_string(gras, Vector2(4, y + 36), T.fatigue_lente, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, H.PALE)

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
