extends Control

# Barre du haut (écu, compagnie, cartouche de la date, trésor, vitesses) et les
# 11 boutons de l'écran de carte (maquette docs/interface/ecrans.md, section 1),
# dans l'habillage bleu nuit et or de l'ancien jeu (theme.gd). Les boutons dont
# la fenêtre n'existe pas encore sont grisés, avec leur raccourci en infobulle.
# L'interface n'agit que par le signal « action » ; elle ne lit que ce qu'on lui montre.

signal action(nom: String)

const Textes = preload("res://affichage/textes.gd")
const Raccourcis = preload("res://affichage/raccourcis.gd")
const T = Textes.T

const H = preload("res://affichage/theme.gd")
const HAUT := 52.0
const MILIEU := 800.0
const FILETS := [300.0, 926.0, 1172.0]      # traits verticaux de la barre
const ECRIN_CARTE := Rect2(1488, 690, 102, 198)

var boutons := {}
var blason: Button
var nom: Label
var rang: Label
var tresor: Label
var conseil: Button     # case du trésor, cliquable comme l'écu
var case_conseil: Label  # « CONSEIL · G » ou « MAISON · G », au-dessus de l'or
var date: Label
var allure: Label        # « En pause » ou « En marche »
var cases := []          # les trois vitesses, toujours visibles
var avis: Label
var _fin_avis := 0.0
var _clic_vitesse := -1.0   # abscisse du dernier clic dans le bouton des vitesses
var mode := "compagnie"   # donné par la scène avant l'ajout à l'arbre
var rangees := {}   # entrées des deux rangées d'outils de la V250, sous la barre
var _couronne := ""   # puissance jouée en mode pays, pour son écu
var _actifs := {}   # boutons toujours actifs (pause, vitesse, zoom)
var _vu := {}       # dernier état montré : on ne refait les styles qu'au changement

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_inside_tree():
		get_window().theme = H.theme()

	# Le décor est dessiné par _draw ; ces deux panneaux vides arrêtent les clics.
	for r in [Rect2(0, 0, 1600, HAUT), ECRIN_CARTE]:
		var arret := Panel.new()
		arret.position = r.position
		arret.size = r.size
		arret.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		add_child(arret)

	blason = _bouton("gouvernement", "", T.blason_aide, false, Rect2(8, 1, 44, 50))
	for etat in ["normal", "hover", "pressed", "disabled"]:
		blason.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	blason.expand_icon = true
	for c in ["icon_normal_color", "icon_pressed_color", "icon_disabled_color"]:
		blason.add_theme_color_override(c, Color.WHITE)
	blason.add_theme_color_override("icon_hover_color", Color(1.25, 1.25, 1.25))
	blason.draw.connect(func():
		if not alertes.is_empty():
			H.losange(blason, Vector2(39, 8), H.NUIT, 8.0)
			H.losange(blason, Vector2(39, 8), H.ALERTE, 5.5))
	nom = _texte(20, H.IVOIRE, "titre", Rect2(58, 5, 236, 28))
	nom.clip_text = true
	nom.mouse_filter = Control.MOUSE_FILTER_PASS
	rang = _texte(11, H.OR, "gras", Rect2(59, 31, 236, 16))
	_bouton("diplomatie", T.diplomatie, T.diplomatie_aide, false, Rect2(308, 8, 138, 36), "couronne")
	_bouton("armees", T.armees, T.armees_aide, false, Rect2(450, 8, 116, 36), "batailles")
	_bouton("journal", T.journal, T.journal_aide, false, Rect2(570, 8, 116, 36), "journal")
	date = _texte(21, H.IVOIRE, "titre", Rect2(702, 19, 196, 30))
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	date.mouse_filter = Control.MOUSE_FILTER_PASS
	# Case « CONSEIL · G » (« MAISON · G » en capitaine) avec l'or : un clic ouvre le
	# Gouvernement ou la Compagnie, comme la case de la V250 (etat_major.gd:454-458).
	# Même action que l'écu (G) : hors de la liste des 11 boutons de la maquette.
	conseil = _bouton("gouvernement", "", T.tresor_aide, false, Rect2(934, 6, 234, 40))
	for etat in ["normal", "hover", "pressed", "disabled"]:
		conseil.add_theme_stylebox_override(etat, StyleBoxEmpty.new() if etat != "hover" else H.boite(Color(1, 1, 1, 0.06), H.TRAIT))
	conseil.disabled = false
	boutons["gouvernement"] = blason
	case_conseil = _texte(11, H.PALE, "gras", Rect2(972, 6, 190, 16))
	case_conseil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tresor = _texte(18, H.OR, "titre", Rect2(972, 20, 190, 26))
	tresor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	allure = _texte(17, H.OR, "italique", Rect2(1180, 8, 122, 36))
	allure.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bouton("pause", "", T.pause_aide % T.pause, true, Rect2(1308, 8, 46, 36), "pause")
	# Les trois vitesses dans un seul bouton : un clic sur une case la choisit.
	var v := _bouton("vitesse", "", "", true, Rect2(1360, 8, 174, 36))
	for etat in ["normal", "hover", "pressed"]:
		v.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	v.gui_input.connect(_viser_vitesse)
	for i in 3:
		var c := _texte(15, H.IVOIRE, "gras", Rect2(i * 59, 0, 56, 36))
		c.text = T.vitesses[i]
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		remove_child(c)
		v.add_child(c)
		cases.append(c)
	_bouton("menu", "", T.menu_aide, false, Rect2(1546, 8, 46, 36), "gestion")

	var y := ECRIN_CARTE.position.y + 10
	for b in [["vues", T.carte, T.carte_aide, false, "vue"], ["chercher", T.loupe, T.loupe_aide, false, "chercher"],
			["moins", "", T.moins_aide, true, "moins"], ["plus", "", T.plus_aide, true, "plus"]]:
		_bouton(b[0], b[1], b[2], b[3], Rect2(ECRIN_CARTE.position.x + 8, y, 86, 40), b[4])
		y += 46

	_rangee(Raccourcis.RANGEE_PARTIE, Rect2(8, HAUT + 6, 760, 30), BoxContainer.ALIGNMENT_BEGIN)
	_rangee(Raccourcis.RANGEE_CARTE, Rect2(1000, HAUT + 6, 592, 30), BoxContainer.ALIGNMENT_END)

	avis = _texte(17, H.IVOIRE, "texte", Rect2(20, 840, 900, 36))
	avis.add_theme_stylebox_override("normal", H.boite(H.ARDOISE, H.CUIVRE, 5, true))
	avis.visible = false

func _exit_tree() -> void:
	if get_window() != null and get_window().theme == H.theme():
		get_window().theme = null

# Décor de la barre (filets, cartouche de la date) et du coin de carte (écrin, boussole).
func _draw() -> void:
	draw_rect(Rect2(0, 0, 1600, HAUT), H.BARRE)
	draw_rect(Rect2(0, 0, 1600, 3), Color("1d3843"))
	draw_line(Vector2(0, 5), Vector2(1600, 5), H.TRAIT)
	for yl in [HAUT - 4, HAUT]:
		draw_line(Vector2(0, yl), Vector2(1600, yl), H.CUIVRE)
	for x in FILETS:
		draw_line(Vector2(x, 12), Vector2(x, HAUT - 12), H.TRAIT)
		H.losange(self, Vector2(x, HAUT / 2), H.CUIVRE, 2.7)
	# La date dans un cartouche aux extrémités biseautées, comme sur l'ancien bandeau.
	var m := HAUT / 2
	draw_colored_polygon(PackedVector2Array([Vector2(690, 4), Vector2(910, 4), Vector2(899, m),
		Vector2(910, HAUT - 3), Vector2(690, HAUT - 3), Vector2(701, m)]), H.PLAQUE)
	for j in [-1, 1]:
		var p := Vector2(MILIEU + j * 99, m)
		draw_polyline(PackedVector2Array([p + Vector2(11 * j, -22), p, p + Vector2(11 * j, 23)]), H.CUIVRE, 1.4, true)
		H.losange(self, p, H.OR, 4.5)
		H.losange(self, p, H.NUIT, 2.2)
	var f := H.police("titre")
	var large := f.get_string_size(T.titre_jeu, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	draw_string(f, Vector2(roundf(MILIEU - large / 2), 18), T.titre_jeu, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, H.OR)
	draw_texture_rect(H.signe("conseil"), Rect2(942, 15, 22, 22), false, H.OR)
	H.ecrin(self, ECRIN_CARTE)
	draw_texture_rect(H.boussole(), Rect2(ECRIN_CARTE.get_center().x - 30, ECRIN_CARTE.position.y - 66, 60, 60), false)

# Met la barre à jour. « etat » vient de la scène : compagnie, date, pause, vitesse.
func montrer(e: Dictionary) -> void:
	if e.get("mode", mode) != mode:
		changer_mode(str(e.mode))
	_couronne = str(e.get("couronne", ""))
	var c: Dictionary = e.compagnie
	var cle := [c.get("nom"), c.get("couleurs"), e.pause, e.vitesse, e.get("nom_du_camp", ""), _couronne]
	if _vu.get("cle") != cle:
		_vu["cle"] = cle
		_styles(c, e.pause, e.vitesse, str(e.get("nom_du_camp", "")))
	date.text = e.date
	_alerte(e.get("alertes", []))
	if rangees.has("buts"):
		var sc := int(e.get("score", -1))
		rangees.buts.text = Raccourcis.libelle("buts") if sc < 0 else T.buts_score % sc
	_tresor(e.get("tresor", {}), str(e.get("nom_du_camp", "")))
	date.tooltip_text = T.date_aide % String.num(e.secondes_par_jour, 2)
	boutons.vitesse.tooltip_text = T.vitesse_aide % e.vitesse

# Rangée d'entrées de la V250 (« Départ · F4 »…). Une entrée qui n'existe pas
# encore reste visible, pâle : un clic dit quel chantier l'apporte.
func _rangee(cles: Array, r: Rect2, alignement: int) -> void:
	var boite := HBoxContainer.new()
	boite.position = r.position
	boite.size = r.size
	boite.alignment = alignement
	boite.add_theme_constant_override("separation", 4)
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(boite)
	for cle in cles:
		var b := Button.new()
		b.text = Raccourcis.libelle(cle)
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(34, r.size.y)
		H.habiller(b, 13)
		b.pressed.connect(_agir.bind(cle))
		boite.add_child(b)
		rangees[cle] = b
	_rangees_selon_mode()

func _rangees_selon_mode() -> void:
	for cle in rangees:
		var b: Button = rangees[cle]
		var ici := Raccourcis.disponible(cle, mode)
		b.modulate = Color.WHITE if ici else Color(1, 1, 1, 0.5)
		b.text = Raccourcis.libelle(cle, mode)
		b.tooltip_text = Raccourcis.aide(cle, mode)

# Le joueur passe de la compagnie à la couronne (ou l'inverse) : les boutons
# s'allument selon les écrans de ce mode (G = Compagnie ou Gouvernement).
func changer_mode(m: String) -> void:
	mode = m
	_vu.clear()
	alertes = []   # le texte des rangées est remis à zéro : l'alerte se repose au prochain montrer()
	for cle in boutons:
		boutons[cle].disabled = not (_actifs.get(cle, false) or ResourceLoader.exists(chemin_ecran(cle, mode)))
	_rangees_selon_mode()

func _tresor(t: Dictionary, qui: String) -> void:
	var b := conseil
	if t.is_empty():
		tresor.text = T.tresor_inconnu
		b.tooltip_text = T.tresor_aide
		return
	tresor.text = T.tresor % nombre(t.or)
	var m: Dictionary = t.get("comptes", {})
	b.tooltip_text = (T.tresor_sans_mois % qui if m.is_empty() else \
		T.tresor_mois % [qui, nombre(m.get("recettes", 0)), nombre(m.get("depenses", 0)), nombre(m.get("solde", 0))]) \
		+ "\n" + T.tresor_aide

# Décision attendue (V250 : « Décision · F8 » allumé) : losange sur l'écu et rangée Couronne.
var alertes: Array = []
func _alerte(a: Array) -> void:
	if a == alertes:
		return
	alertes = a.duplicate()
	blason.queue_redraw()
	if rangees.has("couronne"):
		var b: Button = rangees.couronne
		b.text = T.decision if not a.is_empty() else Raccourcis.libelle("couronne")
		H.allumer(b, not a.is_empty())
		b.tooltip_text = Raccourcis.aide("couronne", mode) if a.is_empty() else \
			T.decision_aide % ", ".join(a.map(func(k): return T.onglets.get(k, k)))

# Rang sous le nom, comme la V250 : CAPITAINE, ou ROYAUME / RÉPUBLIQUE pour une couronne.
static func rang_du_camp(couronne: String) -> String:
	if couronne == "":
		return T.rang_compagnie
	return T.rang_republique if couronne in preload("res://simulation/couronne.gd").REPUBLIQUES else T.rang_couronne

# 12345.6 -> « 12 346 » (espace fine insécable entre les milliers).
static func nombre(v) -> String:
	var n := roundi(float(v))
	var s := str(absi(n))
	var r := ""
	while s.length() > 3:
		r = "\u202f" + s.right(3) + r
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + r

func _styles(c: Dictionary, pause: bool, vitesse: int, camp := "") -> void:
	# L'écu prend les couleurs de la compagnie ; sans compagnie, celles du cabinet,
	# et le nom de la couronne jouée s'il y en a une.
	nom.text = (camp if camp != "" else T.sans_compagnie) if c.is_empty() else c.nom
	nom.tooltip_text = nom.text
	rang.text = rang_du_camp(_couronne if mode == "couronne" else "")
	case_conseil.text = T.maison if mode == "compagnie" else T.conseil
	blason.icon = H.ecu(Color(c.couleurs[0]), Color(c.couleurs[1])) if not c.is_empty() \
		else H.blason(_couronne) if _couronne != "" else H.ecu(H.CASE, H.CUIVRE)
	H.allumer(boutons.pause, pause)
	boutons.pause.tooltip_text = T.pause_aide % (T.reprendre if pause else T.pause)
	allure.text = T.en_pause if pause else T.en_marche
	# La vitesse choisie est pleine d'or quand le temps passe, cerclée d'or en pause.
	for i in cases.size():
		var choisie: bool = i + 1 == vitesse
		cases[i].add_theme_stylebox_override("normal", H.boite(H.OR if choisie and not pause else H.CASE, H.OR if choisie else H.TRAIT))
		cases[i].add_theme_color_override("font_color", H.NUIT if choisie and not pause else H.IVOIRE)

# Clic sur une des trois cases : on avance la vitesse jusqu'à elle
# (la scène ne connaît que « vitesse suivante »). Hors des cases : la suivante.
func _choisir_vitesse() -> void:
	for i in pas_de_vitesse(_clic_vitesse):
		action.emit("vitesse")
	_clic_vitesse = -1.0

func _viser_vitesse(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_clic_vitesse = e.position.x

# Nombre de « vitesse suivante » pour atteindre la case sous l'abscisse x du bouton.
func pas_de_vitesse(x: float) -> int:
	var actuelle := int(_vu.get("cle", [0, 0, 0, 0])[3])
	if x < 0 or actuelle < 1:
		return 1
	return posmod(mini(int(x / 59.0), cases.size() - 1) + 1 - actuelle, cases.size())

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

func _agir(cle: String) -> void:
	action.emit(cle)

func _bouton(cle: String, texte: String, aide: String, actif: bool, r: Rect2, signe := "") -> Button:
	var b := Button.new()
	b.text = texte
	b.tooltip_text = aide
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	# Un bouton d'écran s'allume dès que la scène de l'écran existe.
	_actifs[cle] = actif
	b.disabled = not (actif or ResourceLoader.exists(chemin_ecran(cle, mode)))
	H.habiller(b, 15, signe)
	if texte == "":
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(_choisir_vitesse if cle == "vitesse" else _agir.bind(cle))
	boutons[cle] = b
	add_child(b)
	return b

func _texte(taille: int, couleur: Color, police := "texte", r := Rect2()) -> Label:
	var l := Label.new()
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", H.police(police))
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.position = r.position
	l.size = r.size
	add_child(l)
	return l

# Gardé pour les écrans qui composent encore leurs cadres eux-mêmes.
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
