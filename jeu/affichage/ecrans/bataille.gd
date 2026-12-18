extends Control

# Écran de bataille : regarder une bataille de la partie se jouer, en petits
# carrés, nord en haut. Il ne fait que lire l'instance (simulation/bataille.gd) ;
# tant qu'il est ouvert sur une bataille en cours, le pilote ralentit la campagne
# à un pas par seconde (dix secondes de bataille) pour qu'on puisse la suivre.
# La scène demande en_cours() à chaque image pour régler ce ralenti. Les positions
# sont lissées entre deux pas. Fermer l'écran laisse la bataille finir d'elle-même.

signal ferme

const Lecture = preload("res://affichage/lecture.gd")
const Types = preload("res://simulation/bataille_types.gd")
const T = preload("res://affichage/textes.gd").T
const Interface = preload("res://affichage/interface.gd")

const HAUT := 52.0
const TAILLE := Vector2(1600, 900)
const CUIR := Color("2a1c12")
const OR := Color("c9a24a")
const PAPIER := Color("f1e2c0")
const CHAMP := Color("6f7d45")
const CHAMP_TRAIT := Color(1, 1, 1, 0.05)
const SQ := 16.0
const LARGEUR_MIN := 700.0     # mètres montrés au moins, en largeur
const ECART_MAX := 600.0

var pilote            # fourni par la scène
var cle := ""         # bataille regardée (Lecture.cle_bataille)
var _inst := {}       # dernière instance lue (gardée pour la montrer finie)
var _issue := {}      # entrée du journal une fois la bataille finie
var _suivie := false  # la bataille est encore en cours
var _camps := ["", ""]
var _lieu := ""
var _couleurs := [[Color("255aab"), PAPIER], [Color("a13b33"), PAPIER]]
var _avant := {}      # id de carré -> [x, y, ang] au pas précédent
var _apres := {}
var _t_lu := -1.0
var _depuis := 0.0
var _intervalle := 1.0
var _vue := Rect2(950, 600, 1500, 840)
var _vue_cible := Rect2()
var titre: Label
var sous_titre: Label
var forces: Label
var issue: Label

func _ready() -> void:
	position = Vector2(0, HAUT)
	size = Vector2(TAILLE.x, TAILLE.y - HAUT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bandeau := Panel.new()
	bandeau.position = Vector2.ZERO
	bandeau.size = Vector2(TAILLE.x, 92)
	bandeau.add_theme_stylebox_override("panel", Interface._style(CUIR, OR, 0, 0, 0, 2))
	add_child(bandeau)
	titre = _texte(24, OR, Vector2(20, 6))
	sous_titre = _texte(18, PAPIER, Vector2(20, 38))
	forces = _texte(17, PAPIER, Vector2(20, 62))
	issue = _texte(30, OR, Vector2(0, 100))
	issue.size = Vector2(TAILLE.x, 60)
	issue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	issue.add_theme_stylebox_override("normal", Interface._style(Color(CUIR, 0.85), OR, 0, 2, 0, 2))
	issue.visible = false
	var fermer := Button.new()
	fermer.text = T.bataille_fermer
	fermer.tooltip_text = T.bataille_fermer_aide
	fermer.position = Vector2(TAILLE.x - 250, 24)
	fermer.custom_minimum_size = Vector2(230, 44)
	fermer.focus_mode = Control.FOCUS_NONE
	fermer.add_theme_font_size_override("font_size", 18)
	fermer.add_theme_stylebox_override("normal", Interface._style(Color("4a3220"), OR, 1, 1, 1, 1))
	fermer.add_theme_stylebox_override("hover", Interface._style(Color("4a3220").lightened(0.15), OR, 1, 1, 1, 1))
	fermer.add_theme_color_override("font_color", PAPIER)
	fermer.pressed.connect(_fermer)
	add_child(fermer)
	_lire()
	_vue = _vue_cible

# Vrai tant que la bataille regardée se joue encore : la scène ralentit alors la campagne.
func en_cours() -> bool:
	return _suivie

func _fermer() -> void:
	ferme.emit()
	queue_free()

func _texte(taille: int, couleur: Color, p: Vector2) -> Label:
	var l := Label.new()
	l.position = p
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	add_child(l)
	return l

func _process(dt: float) -> void:
	_depuis += dt
	_lire()
	_vue = Rect2(_vue.position.lerp(_vue_cible.position, minf(1.0, dt * 1.5)),
		_vue.size.lerp(_vue_cible.size, minf(1.0, dt * 1.5)))
	queue_redraw()

func _monde():
	return pilote.partie.monde if pilote != null else null

# Relit la bataille : en cours, ou finie (au journal).
func _lire() -> void:
	var m = _monde()
	if m == null:
		return
	var trouvee := false
	for e in Lecture.batailles(m):
		if e.cle == cle:
			trouvee = true
			_inst = e.inst
			_camps = e.camps
			_lieu = e.lieu
	_suivie = trouvee
	if not trouvee and _issue.is_empty() and not _inst.is_empty():
		for j in Lecture.Bataille.journal(m):
			if Lecture.cle_bataille(j) == cle:
				_issue = j
	if _inst.is_empty():
		return
	for i in 2:
		_couleurs[i] = Lecture.couleurs_du_camp(m, _camps[i])
	if _couleurs[0][0].is_equal_approx(_couleurs[1][0]):
		_couleurs[1] = [Color("a13b33"), PAPIER]
	var b: Dictionary = _inst.b
	if float(b.temps) != _t_lu:
		if _t_lu >= 0.0:
			_intervalle = clampf(_depuis, 0.05, 2.0)
		_t_lu = float(b.temps)
		_depuis = 0.0
		_avant = _apres
		_apres = {}
		for u in b.carres:
			_apres[int(u.id)] = [float(u.x), float(u.y), float(u.ang)]
		_cadrer(b)
	_textes(m, b)

# Cadre la vue sur le gros des carrés encore en ligne (les égarés à plus de
# 600 m du centre n'élargissent pas la vue), au rapport de l'écran.
func _cadrer(b: Dictionary) -> void:
	var points := []
	var somme := Vector2.ZERO
	for u in b.carres:
		if u.mort or u.sorti or u.deroute:
			continue
		var p := Vector2(float(u.x), float(u.y))
		points.append(p)
		somme += p
	if points.is_empty():
		return
	var centre := somme / points.size()
	var r := Rect2(centre, Vector2.ZERO)
	for p in points:
		if p.distance_to(centre) < ECART_MAX:
			r = r.expand(p)
	r = r.grow(160.0)
	var haut_ecran := size.y - 92.0
	var rapport := size.x / haut_ecran
	var w := maxf(maxf(r.size.x, r.size.y * rapport), LARGEUR_MIN)
	var h := w / rapport
	_vue_cible = Rect2(r.get_center() - Vector2(w, h) / 2.0, Vector2(w, h))

func _hommes(b: Dictionary, camp: int) -> int:
	var n := 0.0
	for u in b.carres:
		if int(u.camp) == camp and not u.mort and not u.sorti:
			n += float(u.hommes)
	return roundi(n)

func _textes(m, b: Dictionary) -> void:
	var noms := [Lecture.nom_du_camp(m, _camps[0]), Lecture.nom_du_camp(m, _camps[1])]
	titre.text = T.bataille_titre % _lieu if _lieu != "" else T.bataille_titre_sans_lieu
	sous_titre.text = T.bataille_camps % [noms[0], noms[1], _duree(float(b.temps))]
	var eng: Array = _inst.get("engages", [0, 0])
	forces.text = T.bataille_forces % [noms[0], Interface.nombre(_hommes(b, 0)), Interface.nombre(eng[0]),
		noms[1], Interface.nombre(_hommes(b, 1)), Interface.nombre(eng[1])]
	if not _issue.is_empty():
		var v := int(_issue.vainqueur)
		issue.text = T.bataille_nulle if v < 0 else T.bataille_gagne % noms[v]
		issue.visible = true

static func _duree(s: float) -> String:
	var t := roundi(s)
	return T.bataille_duree % [t / 60, t % 60]

# ---- Dessin ----

func _ecran(p: Vector2) -> Vector2:
	var zone := Rect2(0, 92, size.x, size.y - 92)
	return zone.position + (p - _vue.position) / _vue.size * zone.size

func _echelle() -> float:
	return size.x / _vue.size.x

func _draw() -> void:
	draw_rect(Rect2(Vector2(0, 92), Vector2(size.x, size.y - 92)), CHAMP)
	if _inst.is_empty():
		return
	var k := _echelle()
	# Quadrillage de 100 m, pour l'échelle.
	var x0 := floorf(_vue.position.x / 100.0) * 100.0
	while x0 < _vue.end.x:
		draw_line(_ecran(Vector2(x0, _vue.position.y)), _ecran(Vector2(x0, _vue.end.y)), CHAMP_TRAIT, 1.0)
		x0 += 100.0
	var y0 := floorf(_vue.position.y / 100.0) * 100.0
	while y0 < _vue.end.y:
		draw_line(_ecran(Vector2(_vue.position.x, y0)), _ecran(Vector2(_vue.end.x, y0)), CHAMP_TRAIT, 1.0)
		y0 += 100.0
	var b: Dictionary = _inst.b
	var a := clampf(_depuis / _intervalle, 0.0, 1.0)
	for u in b.carres:
		if u.mort or u.sorti:
			continue
		_carre(u, a, k)
	for f in b.fumee:
		var vie := maxf(float(f.vie), 0.01)
		var op := clampf(float(f.a) * (1.0 - float(f.t) / vie), 0.0, 1.0) * 0.45
		if op > 0.01:
			draw_circle(_ecran(Vector2(float(f.x), float(f.y))), float(f.r) * k, Color(0.92, 0.92, 0.9, op))
	_echelle_dessin(k)

func _carre(u: Dictionary, a: float, k: float) -> void:
	var id := int(u.id)
	var q: Array = _apres.get(id, [float(u.x), float(u.y), float(u.ang)])
	var p: Array = _avant.get(id, q)
	var pos := Vector2(p[0], p[1]).lerp(Vector2(q[0], q[1]), a)
	var ang := lerp_angle(float(p[2]), float(q[2]), a)
	var c: Array = _couleurs[int(u.camp)]
	var fond: Color = c[0]
	var bord: Color = fond.darkened(0.55)
	if u.deroute:
		fond = fond.lerp(PAPIER, 0.55)
		bord = Color(PAPIER, 0.9)
	var genre: String = Types.TYPES.get(str(u.type), {}).get("genre", "inf")
	var cote := maxf(SQ * k, 5.0)
	var avant := Vector2.from_angle(ang)
	var flanc := avant.orthogonal()
	var centre := _ecran(pos)
	var demi_l := cote * (0.75 if genre == "art" else 0.5)
	var demi_p := cote * (0.3 if genre == "art" else 0.5)
	var coins := PackedVector2Array([
		centre + avant * demi_p + flanc * demi_l, centre + avant * demi_p - flanc * demi_l,
		centre - avant * demi_p - flanc * demi_l, centre - avant * demi_p + flanc * demi_l])
	draw_colored_polygon(coins, fond)
	var bordure := coins.duplicate()
	bordure.append(coins[0])
	draw_polyline(bordure, bord, 1.5)
	# Face : un trait clair sur le côté qui regarde l'ennemi ; cavalerie en pointe.
	if genre == "cav" or genre == "lcav":
		draw_line(centre, centre + avant * cote * 0.9, bord, 2.0)
	else:
		draw_line(coins[0], coins[1], bord, 3.0)

func _echelle_dessin(k: float) -> void:
	var o := Vector2(30, size.y - 30)
	draw_line(o, o + Vector2(100.0 * k, 0), PAPIER, 3.0)
	draw_string(get_theme_default_font(), o + Vector2(0, -8), T.bataille_echelle, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PAPIER)
	# Nord en haut, rappelé par une flèche.
	var n := Vector2(size.x - 40, size.y - 30)
	draw_colored_polygon(PackedVector2Array([n + Vector2(0, -34), n + Vector2(-9, -12), n + Vector2(9, -12)]), PAPIER)
	draw_string(get_theme_default_font(), n + Vector2(-6, 6), T.bataille_nord, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPIER)
