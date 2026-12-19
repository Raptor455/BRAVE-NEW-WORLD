extends Node2D

# Livre de campagne, comme l'ancien livre (jeu/livre.gd) : F1 l'ouvre par-dessus la
# carte, six chapitres feuilletés par leur onglet ou ← →, chacun une leçon en trois
# gestes et un bouton « Essayer » qui ouvre l'écran voulu. Il s'ouvre seul au premier
# lancement (réglage local, hors sauvegarde). Ne lit ni n'écrit l'état.

const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_livre.gd").T
const Reglages = preload("res://affichage/reglages.gd")
const CADRE := Rect2(250, 66, 1100, 650)

var scene
var ouvert := false
var chapitre := 0

func _ready() -> void:
	# Au premier lancement du jeu (pas pendant un essai ou une capture lancés par script).
	if not Reglages.drapeau("livre_vu") and not ("-s" in OS.get_cmdline_args() or "--script" in OS.get_cmdline_args()):
		Reglages.lever("livre_vu")
		basculer(true)

func _unhandled_input(e: InputEvent) -> void:
	if ouvert and (e is InputEventKey or (e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN])):
		_garder()
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if e.keycode == KEY_F1:
		basculer(not ouvert)
		_garder()
	elif not ouvert:
		return
	elif e.keycode == KEY_ESCAPE:
		basculer(false)
	elif e.keycode in [KEY_RIGHT, KEY_TAB]:
		feuilleter(1)
	elif e.keycode == KEY_LEFT:
		feuilleter(-1)

func _garder() -> void:
	if is_inside_tree():
		get_viewport().set_input_as_handled()

func basculer(v: bool) -> void:
	ouvert = v
	queue_redraw()

func feuilleter(pas: int) -> void:
	chapitre = posmod(chapitre + pas, T.chapitres.size())
	queue_redraw()

func onglet(i: int) -> Rect2:
	return Rect2(CADRE.position.x + 40 + i * 172, CADRE.position.y + 96, 164, 40)

func bouton_essayer() -> Rect2:
	return Rect2(CADRE.end.x - 360, CADRE.end.y - 96, 320, 48)

# Ouvert, le livre prend tous les clics : un onglet, « Essayer », ou hors du cadre pour fermer.
func clic(p: Vector2, _droit: bool) -> bool:
	if not ouvert:
		return false
	for i in T.chapitres.size():
		if onglet(i).has_point(p):
			chapitre = i
			queue_redraw()
			return true
	if bouton_essayer().has_point(p):
		basculer(false)
		var ecran: String = T.chapitres[chapitre][8]
		var deja = scene.get("ecran") if scene != null else null
		if scene != null and not (is_instance_valid(deja) and deja.scene_file_path.ends_with("/%s.tscn" % ecran)):
			scene.ouvrir_ecran(ecran)
		return true
	if not CADRE.has_point(p):
		basculer(false)
	return true

func _draw() -> void:
	if not ouvert:
		return
	draw_rect(Rect2(0, 0, 1600, 900), Color("030e17b0"))
	H.ecrin(self, CADRE)
	var titre := H.police("titre")
	var gras := H.police("gras")
	var texte := H.police("texte")
	var x := CADRE.position.x + 40
	draw_string(titre, Vector2(x, CADRE.position.y + 56), T.titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, H.IVOIRE)
	draw_string(texte, Vector2(x + 330, CADRE.position.y + 54), T.sous_titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, H.PALE)
	H.filet(self, CADRE.position + Vector2(40, 74), CADRE.size.x - 80)
	for i in T.chapitres.size():
		var r := onglet(i)
		var actif := i == chapitre
		draw_style_box(H.boite(H.MER if actif else H.CASE, H.OR if actif else H.TRAIT, 4), r)
		draw_string(gras, r.position + Vector2(0, 26), T.chapitres[i][0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, H.OR if actif else H.IVOIRE)
	var c: Array = T.chapitres[chapitre]
	var y: float = CADRE.position.y + 190
	var s := H.signe(c[1])
	if s != null:
		draw_texture_rect(s, Rect2(x, y - 34, 44, 44), false, H.OR)
	draw_string(titre, Vector2(x + 60, y), c[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, H.IVOIRE)
	draw_multiline_string(texte, Vector2(x, y + 50), c[3], HORIZONTAL_ALIGNMENT_LEFT, 980, 19, 3, H.IVOIRE)
	draw_multiline_string(texte, Vector2(x, y + 110), c[4], HORIZONTAL_ALIGNMENT_LEFT, 980, 17, 2, H.PALE)
	draw_string(gras, Vector2(x, y + 175), T.gestes.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, H.OR)
	for k in c[5].size():
		var ly: float = y + 215 + k * 48
		draw_circle(Vector2(x + 16, ly - 6), 15, H.CASE)
		draw_arc(Vector2(x + 16, ly - 6), 15, 0, TAU, 32, H.CUIVRE, 1.4, true)
		draw_string(titre, Vector2(x, ly), str(k + 1), HORIZONTAL_ALIGNMENT_CENTER, 32, 17, H.OR)
		draw_string(texte, Vector2(x + 46, ly), c[5][k], HORIZONTAL_ALIGNMENT_LEFT, 930, 18, H.IVOIRE)
	draw_string(texte, Vector2(x, y + 370), c[6], HORIZONTAL_ALIGNMENT_LEFT, 700, 16, H.ALERTE)
	var b := bouton_essayer()
	draw_style_box(H.boite(H.MER, H.OR, 4, true), b)
	draw_string(gras, b.position + Vector2(0, 31), T.essayer % c[7], HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 17, H.OR)
	draw_string(texte, Vector2(x, CADRE.end.y - 30), T.pied, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, H.PALE)
