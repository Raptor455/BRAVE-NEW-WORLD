extends Node2D

# Aide des touches, comme l'aide de l'ancien jeu : « ? » ouvre une planche des
# touches et des gestes par-dessus la carte ; la même touche, Échap ou un clic la
# referment, Tab passe au livre de campagne (F1). Ne lit ni n'écrit l'état.

const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_aide.gd").T
const CADRE := Rect2(150, 96, 1300, 624)
const RANG := 26.0

var ouverte := false

func _unhandled_input(e: InputEvent) -> void:
	# Ouverte, la planche garde la molette et les touches : la carte ne bouge pas dessous.
	if ouverte and (e is InputEventKey or (e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN])):
		if not (e is InputEventKey and e.pressed and not e.echo):
			_garder()
			return
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if ouverte and e.keycode == KEY_TAB:
		basculer(false)
		var livre = get_parent().get_node_or_null("94_livre") if get_parent() != null else null
		if livre != null:
			livre.basculer(true)
		_garder()
	elif e.unicode == "?".unicode_at(0) or e.keycode == KEY_QUESTION or (ouverte and e.keycode == KEY_ESCAPE):
		basculer(not ouverte if e.keycode != KEY_ESCAPE else false)
		_garder()
	elif ouverte:
		_garder()

func _garder() -> void:
	if is_inside_tree():
		get_viewport().set_input_as_handled()

func basculer(v: bool) -> void:
	ouverte = v
	queue_redraw()

func clic(_p: Vector2, _droit: bool) -> bool:
	if not ouverte:
		return false
	basculer(false)
	return true

func _draw() -> void:
	if not ouverte:
		return
	draw_rect(Rect2(0, 0, 1600, 900), Color("030e17a0"))
	H.ecrin(self, CADRE)
	var titre := H.police("titre")
	var gras := H.police("gras")
	var texte := H.police("texte")
	draw_string(titre, CADRE.position + Vector2(40, 56), T.titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, H.IVOIRE)
	H.filet(self, CADRE.position + Vector2(40, 76), CADRE.size.x - 80)
	# Trois colonnes ; chaque groupe dit la sienne.
	var hauts := [CADRE.position.y + 112, CADRE.position.y + 112, CADRE.position.y + 112]
	for g in T.colonnes:
		var col: int = g[1]
		var x: float = CADRE.position.x + 40 + col * 420
		var y: float = hauts[col]
		hauts[col] = y + 28 + g[2].size() * RANG + 18
		draw_string(gras, Vector2(x, y), str(g[0]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, H.OR)
		for k in g[2].size():
			var l: Array = g[2][k]
			var ly: float = y + 28 + k * RANG
			var large := gras.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 16
			draw_style_box(H.boite(H.CASE, H.TRAIT, 4), Rect2(x, ly - 17, maxf(large, 36), 23))
			draw_string(gras, Vector2(x + 8, ly), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, H.OR)
			draw_string(texte, Vector2(x + 134, ly), l[1], HORIZONTAL_ALIGNMENT_LEFT, 270, 16, H.IVOIRE)
	draw_string(texte, Vector2(CADRE.position.x + 40, CADRE.end.y - 30), T.pied, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, H.PALE)
