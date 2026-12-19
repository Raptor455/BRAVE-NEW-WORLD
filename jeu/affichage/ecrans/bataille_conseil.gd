extends Panel

# Conseil de combat, ouvert sur l'écran de bataille quand le camp du joueur se bat
# (bloc 027 openBattle et registre_batailles.gd de la V250) : bandeau, titre et date,
# qui attaque qui et sur quel terrain, les deux armées et leur composition, les
# hommes en présence avec leur jauge, les chances estimées, l'aperçu du champ, et
# quatre choix : livrer bataille (commander), laisser l'IA mener, résolution
# automatique, retraite. Ne fait que lire ; les choix passent par l'écran.

const LectureBataille = preload("res://affichage/lecture_bataille.gd")
const Interface = preload("res://affichage/interface.gd")
const TextesB = preload("res://affichage/ecrans/textes_bataille.gd")
const TB = TextesB.T

const CUIR := Color("2a1c12")
const OR := Color("c9a24a")
const PAPIER := Color("f1e2c0")
const TAILLE := Vector2(820, 600)

signal choix(quoi: String)   # « livrer », « laisser », « auto », « retraite », « registre »

var ecran                    # l'écran de bataille (inst(), couleurs(), nom_du_camp())
var moi := 0
var _c := {}
var _apercu: Control

func _init(e, camp: int) -> void:
	ecran = e
	moi = camp

func _ready() -> void:
	size = TAILLE
	add_theme_stylebox_override("panel", Interface._style(CUIR, OR, 2, 2, 2, 2))
	var inst: Dictionary = ecran.inst()
	_c = LectureBataille.conseil(ecran._monde(), inst, moi)
	var autre: String = ecran.nom_du_camp(1 - moi)
	_ligne(TB.conseil, 15, OR, 14)
	_ligne(TB.conseil_titre % TextesB.de(ecran._lieu) if ecran._lieu != "" else TB.bataille_rase, 26, OR, 34)
	_ligne(_c.date, 15, PAPIER, 70)
	_ligne((TB.conseil_attaque % [autre, _c.nature]) if _c.attaque else (TB.conseil_defend % [autre, _c.nature]), 18, PAPIER, 94)
	for i in 2:
		var x := 30.0 + i * 270.0
		var cp: Dictionary = _c.camps[i]
		_texte(ecran.nom_du_camp(moi if i == 0 else 1 - moi), 19, ecran.couleurs(moi if i == 0 else 1 - moi)[0].lightened(0.35), Vector2(x, 130), 250)
		_texte(", ".join(cp.armees), 14, PAPIER.darkened(0.2), Vector2(x, 156), 250)
		_texte(cp.chef, 13, OR, Vector2(x, 176), 250)
		var compo: Array = cp.compo
		_texte("\n".join(compo.slice(0, 6)), 15, PAPIER, Vector2(x, 200), 250)
	_apercu = Control.new()
	_apercu.position = Vector2(570, 130)
	_apercu.size = Vector2(220, 160)
	_apercu.clip_contents = true
	_apercu.draw.connect(_dessiner_apercu)
	add_child(_apercu)
	_texte(TB.conseil_terrain, 13, OR, Vector2(570, 292), 220)
	# reconnaissance : cours d'eau, marais, temps, renforts en route
	var reco: Array = _c.get("reco", [])
	if not reco.is_empty():
		var l := _texte("\n".join(reco.slice(0, 5)), 12, PAPIER.darkened(0.1), Vector2(30, 318), TAILLE.x - 60)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# le registre des combats, un clic plus loin (bouton_registre de la V250)
	var reg := LinkButton.new()
	reg.text = TB.registre
	reg.tooltip_text = TB.registre_aide
	reg.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	reg.add_theme_color_override("font_color", OR)
	reg.add_theme_font_size_override("font_size", 13)
	reg.position = Vector2(TAILLE.x - 190, 16)
	reg.focus_mode = Control.FOCUS_NONE
	reg.pressed.connect(func(): choix.emit("registre"))
	add_child(reg)
	var barre := Control.new()
	barre.position = Vector2(30, 400)
	barre.size = Vector2(TAILLE.x - 60, 40)
	barre.draw.connect(_dessiner_jauge.bind(barre))
	add_child(barre)
	_ligne(TB.conseil_chances % _c.chances, 18, PAPIER, 450)
	var boutons := [["livrer", TB.livrer, TB.livrer_aide], ["laisser", TB.laisser, TB.laisser_aide],
		["auto", TB.auto, TB.auto_aide], ["retraite", TB.renoncer if _c.attaque else TB.retraite,
		TB.retraite_aide % roundi(100.0 * (1.0 - (LectureBataille.Bataille.RETRAITE_ATT if _c.attaque else LectureBataille.Bataille.RETRAITE_DEF)))]]
	var rang := HBoxContainer.new()
	rang.add_theme_constant_override("separation", 8)
	rang.alignment = BoxContainer.ALIGNMENT_CENTER
	rang.position = Vector2(10, 490)
	rang.size = Vector2(TAILLE.x - 20, 42)
	add_child(rang)
	for i in boutons.size():
		var b := Button.new()
		for etat in ["normal", "hover"]:
			b.add_theme_stylebox_override(etat, ecran.bouton_commandement.get_theme_stylebox(etat))
		b.add_theme_color_override("font_color", PAPIER)
		b.add_theme_font_size_override("font_size", 15)
		b.custom_minimum_size = Vector2(0, 42)
		b.focus_mode = Control.FOCUS_NONE
		b.text = boutons[i][1]
		b.tooltip_text = boutons[i][2]
		b.pressed.connect(func(): choix.emit(boutons[i][0]))
		rang.add_child(b)
	_ligne(TB.conseil_suites, 13, PAPIER.darkened(0.15), 548)

func _ligne(t: String, taille: int, couleur: Color, y: float) -> void:
	var l := _texte(t, taille, couleur, Vector2(0, y), TAILLE.x)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _texte(t: String, taille: int, couleur: Color, p: Vector2, largeur: float) -> Label:
	var l := Label.new()
	l.text = t
	l.position = p
	l.size = Vector2(largeur, 24)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	add_child(l)
	l.size = Vector2(largeur, l.size.y)
	return l

# « Hommes en présence » : deux nombres et une jauge partagée à la couleur des camps.
func _dessiner_jauge(c: Control) -> void:
	var police := get_theme_default_font()
	var h0 := float(_c.camps[0].hommes)
	var h1 := float(_c.camps[1].hommes)
	c.draw_string(police, Vector2(0, 14), TB.conseil_presence, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 13, OR)
	c.draw_string(police, Vector2(0, 14), Interface.nombre(h0), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPIER)
	c.draw_string(police, Vector2(0, 14), Interface.nombre(h1), HORIZONTAL_ALIGNMENT_RIGHT, c.size.x, 16, PAPIER)
	var r := Rect2(0, 24, c.size.x, 12)
	var k := h0 / maxf(1.0, h0 + h1)
	c.draw_rect(r, ecran.couleurs(1 - moi)[0])
	c.draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), ecran.couleurs(moi)[0])
	c.draw_rect(r, OR, false, 1.0)

# Aperçu du champ : collines, bois et les deux armées en formation, nord en haut.
func _dessiner_apercu() -> void:
	var b: Dictionary = ecran.inst().b
	var box := Rect2()
	var premier := true
	for u in b.carres:
		var p := Vector2(float(u.x), float(u.y))
		box = Rect2(p, Vector2.ZERO) if premier else box.expand(p)
		premier = false
	box = box.grow(700.0)
	var k := minf(_apercu.size.x / box.size.x, _apercu.size.y / box.size.y)
	var o := _apercu.size / 2.0 - box.get_center() * k
	_apercu.draw_rect(Rect2(Vector2.ZERO, _apercu.size), Color("8a8a55"))
	for q in b.terrain.collines:
		_apercu.draw_circle(o + Vector2(float(q.x), float(q.y)) * k, float(q.r) * k, Color("a39462"))
	for f in b.terrain.forets:
		_apercu.draw_circle(o + Vector2(float(f.x), float(f.y)) * k, float(f.r) * k, Color("3f5a2c"))
	for m in b.terrain.get("marais", []):
		_apercu.draw_circle(o + Vector2(float(m.x), float(m.y)) * k, float(m.r) * k, Color("5f6e58"))
	var riv: Dictionary = b.terrain.get("riviere", {})
	if not riv.is_empty():
		var pts := PackedVector2Array()
		for q in riv.pts:
			pts.append(o + Vector2(float(q[0]), float(q[1])) * k)
		_apercu.draw_polyline(pts, Color("3f6f86"), maxf(2.0, float(riv.hw) * 2.0 * k))
		for g in riv.passages:
			_apercu.draw_circle(o + Vector2(float(g.x), float(g.y)) * k, 2.5, Color("e6d8a8") if g.k == "gue" else Color("8b6a44"))
	if b.terrain.has("murs"):
		var mp := PackedVector2Array()
		for q in b.terrain.murs.pts:
			mp.append(o + Vector2(float(q[0]), float(q[1])) * k)
		_apercu.draw_colored_polygon(mp, Color("b3a07e"))
		mp.append(mp[0])
		_apercu.draw_polyline(mp, Color("4a4238"), 2.0)
	for u in b.carres:
		if u.mort or ecran._cache(b, u):
			continue
		var p: Vector2 = o + Vector2(float(u.x), float(u.y)) * k
		_apercu.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), ecran.couleurs(int(u.camp))[0])
	_apercu.draw_rect(Rect2(Vector2.ZERO, _apercu.size), OR, false, 1.0)
