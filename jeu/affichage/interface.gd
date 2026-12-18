extends Control

# Barre du haut (blason, compagnie, trésor, date) et les 11 boutons de l'écran
# de carte (maquette docs/interface/ecrans.md, section 1). Les boutons dont
# la fenêtre n'existe pas encore sont grisés, avec leur raccourci en infobulle.
# L'interface n'agit que par le signal « action » ; elle ne lit que ce qu'on lui montre.

signal action(nom: String)

const Textes = preload("res://affichage/textes.gd")
const T = Textes.T

const CUIR := Color("2a1c12")
const CUIR_CLAIR := Color("4a3220")
const OR := Color("c9a24a")
const PAPIER := Color("f1e2c0")
const HAUT := 52.0

var boutons := {}
var blason: Button
var nom: Label
var tresor: Label
var date: Label
var pause_bandeau: Label
var avis: Label
var _fin_avis := 0.0
var mode := "compagnie"   # donné par la scène avant l'ajout à l'arbre
var _vu := {}       # dernier état montré : on ne refait les styles qu'au changement

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var barre := Panel.new()
	barre.position = Vector2.ZERO
	barre.size = Vector2(1600, HAUT)
	barre.add_theme_stylebox_override("panel", _style(CUIR, OR, 0, 0, 0, 2))
	add_child(barre)

	var gauche := HBoxContainer.new()
	gauche.position = Vector2(10, 6)
	gauche.add_theme_constant_override("separation", 10)
	add_child(gauche)
	blason = _bouton("gouvernement", "", T.blason_aide, false, Vector2(40, 40))
	gauche.add_child(blason)
	nom = _texte(22, OR)
	nom.custom_minimum_size = Vector2(300, 40)
	gauche.add_child(nom)
	for b in [["diplomatie", T.diplomatie, T.diplomatie_aide, false],
			["armees", T.armees, T.armees_aide, false],
			["journal", T.journal, T.journal_aide, false]]:
		gauche.add_child(_bouton(b[0], b[1], b[2], b[3], Vector2(118, 40)))

	var droite := HBoxContainer.new()
	droite.position = Vector2(860, 6)
	droite.size = Vector2(730, 40)
	droite.alignment = BoxContainer.ALIGNMENT_END
	droite.add_theme_constant_override("separation", 10)
	add_child(droite)
	tresor = _texte(20, PAPIER)
	tresor.tooltip_text = T.tresor_aide
	tresor.mouse_filter = Control.MOUSE_FILTER_PASS
	droite.add_child(tresor)
	date = _texte(22, PAPIER)
	date.custom_minimum_size = Vector2(230, 40)
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	date.mouse_filter = Control.MOUSE_FILTER_PASS
	droite.add_child(date)
	droite.add_child(_bouton("pause", T.pause, T.pause_aide, true, Vector2(112, 40)))
	droite.add_child(_bouton("vitesse", "", "", true, Vector2(76, 40)))
	droite.add_child(_bouton("menu", "☰", T.menu_aide, false, Vector2(44, 40)))

	var coin := VBoxContainer.new()
	coin.position = Vector2(1490, 640)
	coin.add_theme_constant_override("separation", 6)
	add_child(coin)
	coin.add_child(_bouton("vues", T.carte, T.carte_aide, false, Vector2(96, 40)))
	coin.add_child(_bouton("chercher", T.loupe, T.loupe_aide, false, Vector2(96, 40)))
	coin.add_child(_bouton("moins", "−", T.moins_aide, true, Vector2(96, 40)))
	coin.add_child(_bouton("plus", "+", T.plus_aide, true, Vector2(96, 40)))

	pause_bandeau = _texte(18, OR)
	pause_bandeau.text = T.en_pause
	pause_bandeau.position = Vector2(700, HAUT + 6)
	pause_bandeau.size = Vector2(200, 30)
	pause_bandeau.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_bandeau.add_theme_stylebox_override("normal", _style(Color(CUIR, 0.85), OR, 1, 0, 1, 1))
	add_child(pause_bandeau)

	avis = _texte(18, PAPIER)
	avis.position = Vector2(20, 840)
	avis.size = Vector2(900, 36)
	avis.add_theme_stylebox_override("normal", _style(Color(CUIR, 0.85), OR, 1, 1, 1, 1))
	avis.visible = false
	add_child(avis)

# Met la barre à jour. « etat » vient de la scène : compagnie, date, pause, vitesse.
func montrer(e: Dictionary) -> void:
	var c: Dictionary = e.compagnie
	var cle := [c.get("nom"), c.get("couleurs"), e.pause]
	if _vu.get("cle") != cle:
		_vu["cle"] = cle
		_styles(c, e.pause)
	date.text = e.date
	_tresor(e.get("tresor", {}), str(e.get("nom_du_camp", "")))
	date.tooltip_text = T.date_aide % String.num(e.secondes_par_jour, 2)
	boutons.vitesse.text = "▸".repeat(e.vitesse)
	boutons.vitesse.tooltip_text = T.vitesse_aide % e.vitesse

func _tresor(t: Dictionary, qui: String) -> void:
	if t.is_empty():
		tresor.text = T.tresor_inconnu
		tresor.tooltip_text = T.tresor_aide
		return
	tresor.text = T.tresor % nombre(t.or)
	var m: Dictionary = t.get("comptes", {})
	tresor.tooltip_text = T.tresor_sans_mois % qui if m.is_empty() else \
		T.tresor_mois % [qui, nombre(m.get("recettes", 0)), nombre(m.get("depenses", 0)), nombre(m.get("solde", 0))]

# 12345.6 -> « 12 346 » (espace fine insécable entre les milliers).
static func nombre(v) -> String:
	var n := roundi(float(v))
	var s := str(absi(n))
	var r := ""
	while s.length() > 3:
		r = "\u202f" + s.right(3) + r
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + r

func _styles(c: Dictionary, pause: bool) -> void:
	# Le blason prend les couleurs de la compagnie, qu'il soit actif ou grisé.
	var fond := CUIR_CLAIR if c.is_empty() else Color(c.couleurs[0])
	var bord := OR if c.is_empty() else Color(c.couleurs[1])
	var epaisseur := 1 if c.is_empty() else 4
	nom.text = T.sans_compagnie if c.is_empty() else c.nom
	for etat in ["normal", "disabled", "pressed"]:
		blason.add_theme_stylebox_override(etat, _style(fond, bord, epaisseur, epaisseur, epaisseur, epaisseur))
	blason.add_theme_stylebox_override("hover", _style(fond.lightened(0.15), bord, epaisseur, epaisseur, epaisseur, epaisseur))
	boutons.pause.text = T.reprendre if pause else T.pause
	boutons.pause.add_theme_stylebox_override("normal", _style(OR if pause else CUIR_CLAIR, OR, 1, 1, 1, 1))
	boutons.pause.add_theme_color_override("font_color", CUIR if pause else PAPIER)
	pause_bandeau.visible = pause

func annoncer(texte: String, secondes := 4.0) -> void:
	avis.text = "  " + texte
	avis.visible = true
	_fin_avis = Time.get_ticks_msec() / 1000.0 + secondes

func _process(_dt: float) -> void:
	if avis.visible and Time.get_ticks_msec() / 1000.0 > _fin_avis:
		avis.visible = false

# Convention de la vague 3 : chaque écran est une scène affichage/ecrans/<nom>.tscn.
# En mode compagnie, le blason (G) ouvre l'écran Compagnie au lieu du Gouvernement.
static func chemin_ecran(cle: String, mode := "compagnie") -> String:
	if cle == "gouvernement" and mode == "compagnie":
		cle = "compagnie"
	return "res://affichage/ecrans/%s.tscn" % cle

func _bouton(cle: String, texte: String, aide: String, actif: bool, taille: Vector2) -> Button:
	var b := Button.new()
	b.text = texte
	b.tooltip_text = aide
	b.custom_minimum_size = taille
	b.focus_mode = Control.FOCUS_NONE
	# Un bouton d'écran s'allume dès que la scène de l'écran existe.
	b.disabled = not (actif or ResourceLoader.exists(chemin_ecran(cle, mode)))
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_stylebox_override("normal", _style(CUIR_CLAIR, OR, 1, 1, 1, 1))
	b.add_theme_stylebox_override("hover", _style(CUIR_CLAIR.lightened(0.15), OR, 1, 1, 1, 1))
	b.add_theme_stylebox_override("pressed", _style(OR, OR, 1, 1, 1, 1))
	b.add_theme_stylebox_override("disabled", _style(Color(CUIR_CLAIR, 0.55), Color(OR, 0.35), 1, 1, 1, 1))
	b.add_theme_color_override("font_color", PAPIER)
	b.add_theme_color_override("font_hover_color", PAPIER)
	b.add_theme_color_override("font_disabled_color", Color(PAPIER, 0.38))
	b.pressed.connect(func(): action.emit(cle))
	boutons[cle] = b
	return b

func _texte(taille: int, couleur: Color) -> Label:
	var l := Label.new()
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	return l

static func _style(fond: Color, bord: Color, g: int, h: int, d: int, b: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = bord
	s.border_width_left = g
	s.border_width_top = h
	s.border_width_right = d
	s.border_width_bottom = b
	s.content_margin_left = 8
	s.content_margin_right = 8
	return s

# Nombre de boutons permanents de l'écran (objectif de la maquette : 11).
func compte_boutons() -> int:
	return boutons.size()
