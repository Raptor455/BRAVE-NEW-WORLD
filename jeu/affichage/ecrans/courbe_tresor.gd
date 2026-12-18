extends Control

# Courbe du trésor à 90 jours, dessinée comme le Conseil de l'ancien jeu
# (conseil.gd, trajectoire) : quatre jalons, aire dorée, trait de zéro en saumon
# si la caisse passe dans le rouge. Reçoit « valeurs » = lecture_caisse.prevision().

const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_caisse.gd").T
const SAUMON := Color("f0907c")

var valeurs := {}

func _init() -> void:
	custom_minimum_size = Vector2(0, 190)
	mouse_filter = Control.MOUSE_FILTER_PASS

func _draw() -> void:
	var p: Array = valeurs.get("points", [])
	if p.size() < 4:
		return
	var gras := H.police("gras")
	var texte := H.police("texte")
	var g := 46.0
	var pas := (size.x - 2 * g) / 3.0
	var haut_y := 36.0
	var bas_y := 118.0
	var bas := float(p.min())
	var haut := maxf(float(p.max()), bas + 1.0)
	var pts := PackedVector2Array()
	for i in 4:
		var x := g + i * pas
		pts.append(Vector2(x, bas_y - (bas_y - haut_y) * (float(p[i]) - bas) / (haut - bas)))
		draw_line(Vector2(x, 20), Vector2(x, bas_y + 18), H.TRAIT)
	if bas < 0.0 and haut >= 0.0:
		var y := bas_y - (bas_y - haut_y) * (0.0 - bas) / (haut - bas)
		draw_dashed_line(Vector2(g, y), Vector2(size.x - g, y), SAUMON, 1.0, 5.0)
	var fond := pts.duplicate()
	fond.append(Vector2(pts[3].x, bas_y + 18))
	fond.append(Vector2(pts[0].x, bas_y + 18))
	draw_colored_polygon(fond, Color("e9c18417"))
	draw_polyline(pts, H.OR, 2.2, true)
	for i in 4:
		var q := pts[i]
		var ton: Color = SAUMON if float(p[i]) < 0.0 else H.OR
		draw_circle(q, 5, ton, true, -1, true)
		draw_circle(q, 2, H.NUIT, true, -1, true)
		_centre(gras, q + Vector2(0, -11 if i == 0 or p[i] <= p[i - 1] else 22), T.or_court % _nombre(p[i]), 15, ton)
		_centre(texte, Vector2(q.x, bas_y + 38), T.actuel if i == 0 else T.jalon % (30 * i), 14, H.PALE)
	var note: String = T.note_compagnie if valeurs.get("compagnie", false) else T.note_couronne
	_centre(texte, Vector2(size.x / 2, bas_y + 66), note, 13, Color(H.PALE, 0.8))

func _centre(f: Font, p: Vector2, s: String, taille: int, c: Color) -> void:
	var l := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	draw_string(f, Vector2(roundf(p.x - l / 2), p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, c)

static func _nombre(v) -> String:
	return preload("res://affichage/interface.gd").nombre(v)
