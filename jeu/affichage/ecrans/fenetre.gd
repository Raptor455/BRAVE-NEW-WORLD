extends Control

# Volet de côté commun aux écrans Gouvernement et Diplomatie
# (docs/interface/ecrans.md) : papier vieilli, 450 px à gauche sous la barre,
# la carte reste visible à droite. Une liste, dont chaque ligne s'ouvre
# d'un clic sur son détail ; « ‹ Retour » ou Échap revient à la liste.
# La barre de la scène ferme l'écran (Échap, second clic) ; le bouton ✕
# émet « ferme » puis libère l'écran (contrat de la scène de partie).

signal ferme

const T = preload("res://affichage/ecrans/textes_couronnes.gd").T
const CUIR := Color("2a1c12")
const CUIR_CLAIR := Color("4a3220")
const OR := Color("c9a24a")
const PAPIER := Color("f1e2c0")
const ENCRE := Color("2b2016")
const ROUGE := Color("8e1f1a")
const HAUT := 52.0
const LARGEUR := 450.0

var pilote             # fourni par la scène de partie avant l'ouverture
var boutons := {}      # boutons permanents (le compte de la maquette)
var titre: Label
var onglets: HBoxContainer
var actes: HBoxContainer
var liste: VBoxContainer
var retour: Button
var _detail := false
var _attente := 0.0

func _ready() -> void:
	position = Vector2(0, HAUT)
	size = Vector2(LARGEUR, 900 - HAUT)
	var fond := Panel.new()
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	fond.add_theme_stylebox_override("panel", style(PAPIER, OR, 0, 0, 3, 3))
	add_child(fond)
	var colonne := VBoxContainer.new()
	colonne.position = Vector2(16, 10)
	colonne.size = Vector2(LARGEUR - 32, size.y - 20)
	colonne.add_theme_constant_override("separation", 8)
	add_child(colonne)
	var tete := HBoxContainer.new()
	colonne.add_child(tete)
	titre = texte(26, ENCRE)
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tete.add_child(titre)
	tete.add_child(bouton("fermer", "✕", T.fermer_aide, Vector2(40, 36), _fermer))
	onglets = HBoxContainer.new()
	colonne.add_child(onglets)
	retour = bouton("", T.retour, T.retour_aide, Vector2(110, 34), fermer_detail)
	boutons.erase("")
	retour.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	retour.visible = false
	colonne.add_child(retour)
	var defile := ScrollContainer.new()
	defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	colonne.add_child(defile)
	liste = VBoxContainer.new()
	liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	liste.add_theme_constant_override("separation", 4)
	defile.add_child(liste)
	actes = HBoxContainer.new()
	actes.add_theme_constant_override("separation", 6)
	actes.custom_minimum_size = Vector2(LARGEUR - 32, 0)
	colonne.add_child(actes)
	construire()
	rafraichir()

# À écrire par chaque écran : ses boutons, puis sa liste.
func construire() -> void:
	pass

func montrer_liste() -> void:
	pass

func rafraichir() -> void:
	if not _detail:
		montrer_liste()

# Relit l'état deux fois par seconde : l'écran suit la partie qui avance.
func _process(dt: float) -> void:
	_attente += dt
	if _attente >= 0.5:
		_attente = 0.0
		rafraichir()

func _input(e: InputEvent) -> void:
	if _detail and e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		fermer_detail()
		get_viewport().set_input_as_handled()

func _fermer() -> void:
	ferme.emit()
	queue_free()

func monde():
	return pilote.partie.monde if pilote != null else null

func mode() -> String:
	return str(pilote.get("mode")) if pilote != null and pilote.get("mode") != null else "compagnie"

func joueur() -> String:
	return pilote.joueur if pilote != null else ""

func vider() -> void:
	for n in liste.get_children():
		liste.remove_child(n)
		n.queue_free()

func ouvrir_detail(lignes: Array) -> void:
	_detail = true
	retour.visible = true
	vider()
	for l in lignes:
		ajouter(l)

func fermer_detail() -> void:
	_detail = false
	retour.visible = false
	rafraichir()

# Une ligne de la liste : un texte, ou [texte, aide, action au clic, couleur].
func ajouter(l) -> Control:
	var d: Array = l if l is Array else [l]
	var a: Callable = d[2] if d.size() > 2 and d[2] is Callable else Callable()
	var c: Control
	if a.is_valid():
		var b := Button.new()
		b.text = d[0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.flat = true
		b.add_theme_color_override("font_color", d[3] if d.size() > 3 else ENCRE)
		b.add_theme_color_override("font_hover_color", ROUGE)
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(a)
		c = b
	else:
		var t := texte(18, d[3] if d.size() > 3 else ENCRE)
		t.text = d[0]
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.mouse_filter = Control.MOUSE_FILTER_PASS
		c = t
	c.tooltip_text = d[1] if d.size() > 1 else ""
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	liste.add_child(c)
	return c

func intertitre(t: String) -> void:
	var l := ajouter([t, "", null, ROUGE])
	l.add_theme_font_size_override("font_size", 20)

# Bouton permanent : compté, grisé avec sa raison en infobulle quand il ne peut agir.
func bouton(cle: String, t: String, aide: String, taille: Vector2, a: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = aide
	b.custom_minimum_size = taille
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_stylebox_override("normal", style(CUIR_CLAIR, OR, 1, 1, 1, 1))
	b.add_theme_stylebox_override("hover", style(CUIR_CLAIR.lightened(0.15), OR, 1, 1, 1, 1))
	b.add_theme_stylebox_override("pressed", style(OR, OR, 1, 1, 1, 1))
	b.add_theme_stylebox_override("disabled", style(Color(CUIR_CLAIR, 0.45), Color(OR, 0.35), 1, 1, 1, 1))
	b.add_theme_color_override("font_color", PAPIER)
	b.add_theme_color_override("font_hover_color", PAPIER)
	b.add_theme_color_override("font_pressed_color", CUIR)
	b.add_theme_color_override("font_disabled_color", Color(PAPIER, 0.45))
	b.pressed.connect(a)
	boutons[cle] = b
	return b

func griser(cle: String, raison: String) -> void:
	boutons[cle].disabled = raison != ""
	if raison != "":
		boutons[cle].tooltip_text = raison

func compte_boutons() -> int:
	return boutons.size()

func texte(taille: int, couleur: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	return l

static func style(fond: Color, bord: Color, g: int, h: int, d: int, b: int) -> StyleBoxFlat:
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
