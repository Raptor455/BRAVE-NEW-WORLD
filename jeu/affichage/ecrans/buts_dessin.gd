extends Control

# Dessins de l'écran Buts, comme l'ancien bloc 162 (butsListe, butsClassement,
# butsCourbe) : « buts » = les cinq buts avec jauge, mesure et points ;
# « classement » = les puissances et leur score ; « courbe » = le score année par année ;
# « bilan » = six cases (lieux, Amérique, trésor, commerce, marine, traités).
# valeurs.choisir (facultatif) reçoit le clic : indice du but, ou puissance du classement.

const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_buts.gd").T
const VERT := Color("92dfbd")
const RANG_BUT := 104.0
const RANG_CLASSEMENT := 34.0

var valeurs := {}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS

func _ready() -> void:
	match valeurs.get("genre", ""):
		"buts": custom_minimum_size = Vector2(0, RANG_BUT * valeurs.buts.size())
		"classement": custom_minimum_size = Vector2(0, RANG_CLASSEMENT * (valeurs.lignes.size() + 1) + 4)
		"courbe": custom_minimum_size = Vector2(0, 160)
		"bilan": custom_minimum_size = Vector2(0, RANG_BILAN * 3)
	if valeurs.has("choisir"):
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

const RANG_BILAN := 64.0

func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and valeurs.has("choisir")):
		return
	# Le clic est pris ici, et l'écran se refait après : sinon il traverserait jusqu'à la carte.
	accept_event()
	match valeurs.get("genre", ""):
		"buts":
			var i := floori(e.position.y / RANG_BUT)
			if i >= 0 and i < valeurs.buts.size():
				valeurs.choisir.call_deferred(i)
		"classement":
			var i := floori(e.position.y / RANG_CLASSEMENT) - 1
			if i >= 0 and i < valeurs.lignes.size():
				valeurs.choisir.call_deferred(valeurs.lignes[i].p)

func _draw() -> void:
	match valeurs.get("genre", ""):
		"buts": _buts()
		"classement": _classement()
		"courbe": _courbe()
		"bilan": _bilan()

func _bilan() -> void:
	var gras := H.police("gras")
	var titre := H.police("titre")
	var texte := H.police("texte")
	var b: Dictionary = valeurs.bilan
	var nombres := [b.lieux, b.amerique, b.or, b.commerce, b.navires, b.traites]
	var w := (size.x - 6) / 2.0
	for i in 6:
		var r := Rect2((i % 2) * (w + 6), floori(i / 2.0) * RANG_BILAN, w, RANG_BILAN - 6)
		draw_style_box(H.boite(H.CASE, H.TRAIT, 4), r)
		var c: Array = T.cases[i]
		draw_string(gras, r.position + Vector2(10, 22), c[0], HORIZONTAL_ALIGNMENT_LEFT, w - 80, 14, H.IVOIRE)
		draw_string(titre, r.position + Vector2(w - 78, 24), str(nombres[i]), HORIZONTAL_ALIGNMENT_RIGHT, 68, 19, H.OR)
		var sous: String = c[1] % b.origine if i == 0 else c[1]
		draw_string(texte, r.position + Vector2(10, 46), sous, HORIZONTAL_ALIGNMENT_LEFT, w - 16, 13, H.PALE)

func _buts() -> void:
	var titre := H.police("titre")
	var gras := H.police("gras")
	var texte := H.police("texte")
	var w := size.x
	for i in valeurs.buts.size():
		var b: Dictionary = valeurs.buts[i]
		var y: float = i * RANG_BUT
		var ok: bool = b.part >= 1.0
		var ton: Color = VERT if ok else H.OR
		draw_style_box(H.boite(H.CASE, VERT if ok else H.TRAIT, 4), Rect2(0, y, w, RANG_BUT - 6))
		if ok:
			draw_polyline(PackedVector2Array([Vector2(9, y + 18), Vector2(14, y + 24), Vector2(23, y + 11)]), VERT, 2.4, true)
		else:
			draw_arc(Vector2(16, y + 17), 7, 0, TAU, 20, H.PALE, 1.6, true)
		draw_string(titre, Vector2(32, y + 24), b.nom, HORIZONTAL_ALIGNMENT_LEFT, w - 110, 18, H.IVOIRE)
		draw_string(gras, Vector2(w - 78, y + 24), T.points % b.points, HORIZONTAL_ALIGNMENT_RIGHT, 68, 15, ton)
		draw_multiline_string(texte, Vector2(32, y + 44), b.texte, HORIZONTAL_ALIGNMENT_LEFT, w - 44, 13, 2, H.PALE)
		draw_rect(Rect2(32, y + 72, w - 44, 6), H.NUIT)
		draw_rect(Rect2(32, y + 72, (w - 44) * clampf(b.part, 0, 1), 6), ton)
		var m: String = b.mesure + (T.depuis % _annee(b.jour) if ok and b.jour > 0 else "")
		draw_string(texte, Vector2(32, y + 92), m, HORIZONTAL_ALIGNMENT_LEFT, w - 44, 13, H.IVOIRE)

static func _annee(jour: int) -> int:
	return int(preload("res://simulation/temps.gd").calendrier(jour).annee)

func _classement() -> void:
	var gras := H.police("gras")
	var titre := H.police("titre")
	var w := size.x
	var xs: Array = [6.0, 26.0, w * 0.44, w * 0.57, w * 0.68]
	for c in 5:
		draw_string(gras, Vector2(xs[c], 18), T.colonnes[c], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, H.OR)
	for i in valeurs.lignes.size():
		var r: Dictionary = valeurs.lignes[i]
		var y: float = RANG_CLASSEMENT * (i + 1)
		if r.p == valeurs.get("moi", ""):
			draw_rect(Rect2(0, y, w, RANG_CLASSEMENT - 4), Color(H.OR, 0.1))
		elif r.p == valeurs.get("rival", ""):
			draw_rect(Rect2(0, y, w, RANG_CLASSEMENT - 4), Color(VERT, 0.18))
			draw_rect(Rect2(0, y + 3, 3, RANG_CLASSEMENT - 10), VERT)
		draw_line(Vector2(0, y + RANG_CLASSEMENT - 3), Vector2(w, y + RANG_CLASSEMENT - 3), H.TRAIT)
		var b: float = y + 22
		draw_string(gras, Vector2(xs[0], b), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, H.PALE)
		draw_circle(Vector2(xs[1] + 5, b - 5), 5, Color(r.couleur), true, -1, true)
		draw_string(titre, Vector2(xs[1] + 16, b), r.nom, HORIZONTAL_ALIGNMENT_LEFT, xs[2] - xs[1] - 20, 16, H.IVOIRE)
		draw_string(gras, Vector2(xs[2], b), T.faits % r.faits, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, H.PALE)
		draw_string(gras, Vector2(xs[3], b), str(r.score), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, H.OR)
		draw_string(gras, Vector2(xs[4], b), r.verdict, HORIZONTAL_ALIGNMENT_LEFT, w - xs[4], 13, H.IVOIRE)

func _courbe() -> void:
	var texte := H.police("texte")
	var w := size.x
	var g := 30.0
	var haut := 10.0
	var bas := 136.0
	var y_de := func(s: float) -> float: return bas - (bas - haut) * s / 100.0
	var an0 := float(valeurs.an0)
	var an1 := maxf(an0 + 1, float(valeurs.an1))
	var x_de := func(a: float) -> float: return g + (w - g - 10) * (a - an0) / (an1 - an0)
	for s in [0, 45, 70, 85, 100]:
		var y: float = y_de.call(s)
		draw_line(Vector2(g, y), Vector2(w - 10, y), H.TRAIT)
		draw_string(texte, Vector2(0, y + 4), str(s), HORIZONTAL_ALIGNMENT_RIGHT, g - 6, 11, H.PALE)
	draw_string(texte, Vector2(g, bas + 18), str(int(an0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, H.PALE)
	draw_string(texte, Vector2(w - 60, bas + 18), str(int(an1)), HORIZONTAL_ALIGNMENT_RIGHT, 50, 12, H.PALE)
	for p in valeurs.series:
		var pts := PackedVector2Array()
		for q in valeurs.series[p].points:
			pts.append(Vector2(x_de.call(float(q[0])), y_de.call(float(q[1]))))
		# La puissance montrée et celle qu'on compare ressortent, les autres s'effacent.
		var vue: bool = not valeurs.has("moi") or p == valeurs.moi or p == valeurs.get("rival", "")
		draw_polyline(pts, Color(Color(valeurs.series[p].couleur), 1.0 if vue else 0.3), 3.0 if vue else 1.5, true)
