extends Control

# Volet de côté commun aux écrans Gouvernement et Diplomatie
# (docs/interface/ecrans.md) : écrin bleu nuit et or (theme.gd), 450 px à gauche sous la barre,
# la carte reste visible à droite. Une liste, dont chaque ligne s'ouvre
# d'un clic sur son détail ; la ligne « ‹ Retour » ou Échap revient à la liste.
# La barre de la scène ferme l'écran (Échap, second clic) ; le bouton ✕
# émet « ferme » puis libère l'écran (contrat de la scène de partie).

signal ferme

const T = preload("res://affichage/ecrans/textes_couronnes.gd").T
const H = preload("res://affichage/theme.gd")
# Noms d'origine, gardés pour les écrans qui en héritent : le « papier » est
# devenu l'ivoire du texte, l'« encre » aussi, le « cuir » le bleu nuit des cases.
const CUIR := H.NUIT
const CUIR_CLAIR := H.CASE
const OR := H.OR
const PAPIER := H.IVOIRE
const ENCRE := H.IVOIRE
const ROUGE := H.ALERTE
const HAUT := 52.0
const LARGEUR := 450.0

var pilote             # fourni par la scène de partie avant l'ouverture
var boutons := {}      # boutons permanents (le compte de la maquette)
var titre: Label
var onglets: HBoxContainer
var actes: HBoxContainer
var liste: VBoxContainer
var _filet: Control
var _colonne: VBoxContainer
var agrandissable := false   # F11 agrandit ou réduit le volet (Couronne, État-major, comme la V250)
var grand := false
const GRAND := 1000.0
var _detail := false
var _prevues := []     # lignes préparées par montrer_liste(), posées si elles changent
var _signature := ""
var _attente := 0.0

func _ready() -> void:
	position = Vector2(0, HAUT)
	size = Vector2(LARGEUR, 900 - HAUT)
	var colonne := VBoxContainer.new()
	_colonne = colonne
	colonne.position = Vector2(18, 16)
	colonne.size = Vector2(LARGEUR - 36, size.y - 34)
	colonne.add_theme_constant_override("separation", 8)
	add_child(colonne)
	var tete := HBoxContainer.new()
	colonne.add_child(tete)
	titre = texte(26, ENCRE)
	titre.add_theme_font_override("font", H.police("titre"))
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tete.add_child(titre)
	tete.add_child(bouton("fermer", "✕", T.fermer_aide, Vector2(40, 36), _fermer))
	_filet = Control.new()
	_filet.custom_minimum_size = Vector2(0, 7)
	_filet.draw.connect(func(): H.filet(_filet, Vector2(0, 3), _filet.size.x))
	colonne.add_child(_filet)
	onglets = HBoxContainer.new()
	onglets.add_theme_constant_override("separation", 6)
	colonne.add_child(onglets)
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
	actes.custom_minimum_size = Vector2(LARGEUR - 36, 0)
	colonne.add_child(actes)
	construire()
	rafraichir()

func _draw() -> void:
	H.ecrin(self, Rect2(4, 6, size.x - 6, size.y - 12))

# À écrire par chaque écran : ses boutons, puis sa liste.
func construire() -> void:
	pass

func montrer_liste() -> void:
	pass

# Relit l'état ; ne refait la liste que si ce qu'elle montre a changé,
# pour garder le survol et les infobulles stables.
func rafraichir() -> void:
	if _detail:
		return
	_prevues = []
	montrer_liste()
	_poser(_prevues)

# Relit l'état deux fois par seconde : l'écran suit la partie qui avance.
func _process(dt: float) -> void:
	_attente += dt
	if _attente >= 0.5:
		_attente = 0.0
		rafraichir()

# F11 sur un volet agrandissable : passe à 1 000 px de large et revient ;
# ailleurs, F11 garde le plein écran (calque du temps).
func _unhandled_key_input(e: InputEvent) -> void:
	if agrandissable and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F11:
		agrandir(not grand)
		get_viewport().set_input_as_handled()

func agrandir(oui: bool) -> void:
	grand = oui
	var w := GRAND if oui else LARGEUR
	size.x = w
	_colonne.size.x = w - 36
	queue_redraw()

func _input(e: InputEvent) -> void:
	if _detail and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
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

func _poser(lignes: Array) -> void:
	var sig := ""
	for l in lignes:
		var d: Array = l if l is Array else [l]
		sig += "%s|%s|%s\n" % [d[0], d[1] if d.size() > 1 else "", d[3] if d.size() > 3 else ""]
	if sig == _signature:
		return
	_signature = sig
	for n in liste.get_children():
		liste.remove_child(n)
		n.queue_free()
	for l in lignes:
		_creer(l)

func ouvrir_detail(lignes: Array) -> void:
	_detail = true
	_poser([[T.retour, T.retour_aide, fermer_detail]] + lignes)

func fermer_detail() -> void:
	_detail = false
	rafraichir()

# Prépare une ligne : un texte, ou [texte, aide, action au clic, couleur, taille],
# ou [{"dessin": script Control, "valeurs": {…}}] pour une courbe.
func ajouter(l) -> void:
	_prevues.append(l)

func intertitre(t: String) -> void:
	ajouter([t, "", null, OR, 20])

func _creer(l) -> void:
	var d: Array = l if l is Array else [l]
	var a: Callable = d[2] if d.size() > 2 and d[2] is Callable else Callable()
	var c: Control
	if d[0] is Dictionary:      # dessin : {"dessin": chemin d'un script Control, "valeurs": {…}}
		c = load(d[0].dessin).new()
		c.valeurs = d[0].valeurs
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		liste.add_child(c)
		return
	if a.is_valid():
		var b := Button.new()
		b.text = d[0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # une ligne longue passe à la ligne, la fenêtre garde sa largeur
		b.focus_mode = Control.FOCUS_NONE
		b.flat = true
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_color_override("font_color", d[3] if d.size() > 3 else ENCRE)
		b.add_theme_color_override("font_hover_color", OR)
		b.add_theme_stylebox_override("hover", H.boite(H.MER, H.TRAIT))
		b.add_theme_font_size_override("font_size", 17)
		b.clip_text = true      # une ligne trop longue ne pousse pas l'écran hors du cadre
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.pressed.connect(a)
		c = b
	else:
		var t := texte(17, d[3] if d.size() > 3 else ENCRE)
		t.text = d[0]
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.mouse_filter = Control.MOUSE_FILTER_PASS
		c = t
	c.tooltip_text = d[1] if d.size() > 1 else ""
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if d.size() > 5 and d[5] is Dictionary:
		_glissable(c, d[5])
	if d.size() > 4:
		c.add_theme_font_size_override("font_size", d[4])
		if d[4] >= 20:      # intertitres : la police des titres, un peu d'air au-dessus
			c.add_theme_font_override("font", H.police("titre"))
			var air := StyleBoxEmpty.new()
			air.content_margin_top = 8
			air.content_margin_left = 4
			c.add_theme_stylebox_override("normal", air)
	liste.add_child(c)

# Glisser-déposer (commandement150.gd, entree) : {"glisser": données} sur la ligne
# qu'on prend, {"deposer": Callable(données), "accepte": Callable(données) -> bool} sur
# celle qui la reçoit.
func _glissable(c: Control, g: Dictionary) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.set_drag_forwarding(func(_p):
		if not g.has("glisser"):
			return null
		var apercu := texte(15, OR)
		apercu.text = c.get("text")
		c.set_drag_preview(apercu)
		return g.glisser,
		func(_p, donnees): return g.has("deposer") and donnees is Dictionary and (not g.has("accepte") or g.accepte.call(donnees)),
		func(_p, donnees): g.deposer.call(donnees))

# Bouton permanent : compté, grisé avec sa raison en infobulle quand il ne peut agir.
func bouton(cle: String, t: String, aide: String, taille: Vector2, a: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = aide
	b.custom_minimum_size = taille
	b.focus_mode = Control.FOCUS_NONE
	H.habiller(b, 15)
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
	s.set_corner_radius_all(4)
	s.content_margin_left = 8
	s.content_margin_right = 8
	return s
