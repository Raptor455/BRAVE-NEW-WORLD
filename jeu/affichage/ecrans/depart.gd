extends Control

# Écran de départ (F4, et au lancement) : jouer une puissance ou un capitaine,
# avec la difficulté. Repris de l'écran « Nouvelle campagne » de la V250
# (depart.gd à la racine), mêmes places et mêmes touches : Tab change de
# parcours, ↑ ↓ la puissance, ← → la difficulté, Entrée commence, Échap revient.
# Le choix reste local jusqu'à la confirmation ; il passe alors par le pilote
# (commandes prendre_couronne et choisir_difficulte).

signal ferme
signal ouvrir(nom: String)

const H = preload("res://affichage/theme.gd")
const TD = preload("res://affichage/textes_depart.gd")
const T = TD.T
const Depart = preload("res://simulation/depart.gd")

const OR := H.OR
const BORD := H.CUIVRE
const FILET := Color("ae95615c")
const TEXTE := H.IVOIRE
const PALE := H.PALE
const SAUMON := Color("ffa98a")
const NUIT := Color("081921")
const BLEU := Color("0d2530")
const ACTIF := Color("204756")
const FOND := Color("102c3a")
const MODES := ["couronne", "quebec", "capitaine"]
const QUEBEC_PRET := false   # Québec guidé revient avec son chantier (Q1)

var pilote                 # fourni par la scène avant l'ouverture
var mode := "couronne"
var pays := "fra"
var difficulte := "normal"
var confirmer := false
var message := ""
var survol := ""
var zones := {}
var _port: Texture2D
var _capitaine: Texture2D

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if pilote != null:
		var p: String = pilote.Couronne.puissance_du_joueur(pilote.partie.monde, pilote.joueur)
		if TD.CAPITALES.has(p):
			pays = p
		elif pilote.partie_engagee():
			mode = "capitaine"
		difficulte = Depart.difficulte(pilote.partie.monde)

# ---- Choix ----

func agir(cle: String) -> void:
	if cle == "":
		return
	if cle == "retour":
		if confirmer:
			confirmer = false
		else:
			fermer()
			return
	elif confirmer and cle != "valider":
		return
	elif cle.begins_with("mode:"):
		var m := cle.get_slice(":", 1)
		if m == "quebec" and not QUEBEC_PRET:
			message = T.quebec_absent
			queue_redraw()
			return
		mode = m
	elif cle.begins_with("pays:"):
		pays = cle.get_slice(":", 1)
	elif cle.begins_with("dif:"):
		difficulte = cle.get_slice(":", 1)
	elif cle == "commencer":
		if pilote != null and pilote.partie_engagee():
			confirmer = true
		else:
			commencer()
			return
	elif cle == "valider":
		commencer()
		return
	message = ""
	queue_redraw()

# Remplace la partie si elle avait commencé, puis prend la puissance ou laisse
# le formulaire de la compagnie s'ouvrir. Un refus reste affiché.
func commencer() -> void:
	confirmer = false
	if pilote == null:
		return
	if pilote.partie_engagee():
		pilote.nouvelle_partie()
	var r: String = pilote.commencer("couronne" if mode == "couronne" else "compagnie", pays, difficulte)
	if r != "":
		message = r
		queue_redraw()
		return
	fermer()
	if mode == "capitaine":
		ouvrir.emit("gouvernement")

func fermer() -> void:
	ferme.emit()
	queue_free()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var c := cible(e.position)
		if c != survol:
			survol = c
			queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		agir(cible(e.position))
	accept_event()

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	get_viewport().set_input_as_handled()
	if e.keycode in [KEY_ESCAPE, KEY_F4]:
		agir("retour")
	elif e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		agir("valider" if confirmer else "commencer")
	elif confirmer:
		return
	elif e.keycode == KEY_TAB:
		var choix := MODES.filter(func(m): return m != "quebec" or QUEBEC_PRET)
		agir("mode:" + choix[posmod(choix.find(mode) + (-1 if e.shift_pressed else 1), choix.size())])
	elif e.keycode in [KEY_UP, KEY_DOWN] and mode == "couronne":
		var k := TD.CAPITALES.keys()
		agir("pays:" + k[posmod(k.find(pays) + (-1 if e.keycode == KEY_UP else 1), k.size())])
	elif e.keycode in [KEY_LEFT, KEY_RIGHT]:
		var k := Depart.NIVEAUX
		agir("dif:" + k[posmod(k.find(difficulte) + (-1 if e.keycode == KEY_LEFT else 1), k.size())])

func cible(p: Vector2) -> String:
	for cle in zones:
		if zones[cle].has_point(p):
			return cle
	return ""

# ---- Dessin (places de la V250, écran de 1600 × 900) ----

func boite(r: Rect2, fond: Color, bord := FILET, rayon := 6) -> void:
	draw_style_box(H.boite(fond, bord, rayon), r)

func mot(x: float, y: float, s: String, w: int, t := 17, c := TEXTE, police := "texte", al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := H.police(police)
	while t > 13 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > w:
		t -= 1
	draw_string(f, Vector2(x, y), s, al, w, t, c)

func centre(x: float, y: float, s: String, w: int, t := 17, c := TEXTE, police := "gras") -> void:
	mot(x - w / 2.0, y, s, w, t, c, police, HORIZONTAL_ALIGNMENT_CENTER)

func paragraphe(x: int, y: int, s: String, w: int, t := 17, c := PALE) -> void:
	var f := H.police("texte")
	var ligne := ""
	for terme in s.split(" ", false):
		var apres := terme if ligne == "" else ligne + " " + terme
		if ligne != "" and f.get_string_size(apres, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > w:
			mot(x, y, ligne, w, t, c)
			ligne = terme
			y += t + 6
		else:
			ligne = apres
	mot(x, y, ligne, w, t, c)

func bouton(r: Rect2, cle: String, s: String, actif := false, t := 17, eteint := false) -> void:
	zones[cle] = r
	var c := r.get_center()
	boite(r, OR if actif else ACTIF if survol == cle and not eteint else FOND, OR if actif or (survol == cle and not eteint) else BORD)
	centre(c.x, c.y + 6, s, int(r.size.x) - 22, t, NUIT if actif else Color(TEXTE, 0.4) if eteint else TEXTE)

func filet(x: int, y: int, w: int) -> void:
	draw_line(Vector2(x, y), Vector2(x + w, y), FILET)

func _draw() -> void:
	zones.clear()
	draw_rect(Rect2(0, 0, 1600, 900), Color("04121dd3"))
	boite(Rect2(109, 70, 1382, 760), NUIT, BORD, 12)
	boite(Rect2(115, 76, 1370, 748), BLEU, FILET, 8)
	draw_texture_rect(H.boussole(), Rect2(150, 110, 75, 75), false)
	mot(245, 135, T.bandeau, 379, 15, OR, "gras")
	mot(244, 174, T.titre, 392, 32, TEXTE, "titre")
	for i in MODES.size():
		var m: String = MODES[i]
		bouton(Rect2(782 + i * 224, 123, 212, 53), "mode:" + m, T.modes[m], mode == m, 18, m == "quebec" and not QUEBEC_PRET)
	filet(151, 199, 1296)
	draw_line(Vector2(626, 221), Vector2(626, 686), FILET)
	if mode == "couronne":
		couronnes()
	else:
		compagnie()
	filet(151, 710, 1296)
	if confirmer:
		confirmation()
		return
	bouton(Rect2(151, 742, 236, 50), "retour", T.retour, false, 16)
	var aide: String = T.aide_couronne if mode == "couronne" else T.aide_capitaine
	centre(787, 773, message if message != "" else aide, 697, 16, SAUMON if message != "" else PALE, "texte")
	bouton(Rect2(1175, 742, 270, 50), "commencer", T.creer if mode == "capitaine" else T.commencer, true, 18)

func couronnes() -> void:
	mot(154, 241, T.choisir, 360, 15, OR, "gras")
	mot(494, 241, T.tresor, 90, 14, PALE, "gras", HORIZONTAL_ALIGNMENT_RIGHT)
	var i := 0
	for k in TD.CAPITALES:
		var cle: String = "pays:" + k
		var r := Rect2(151, 257 + 87 * i, 447, 78)
		var y := r.position.y
		zones[cle] = r
		boite(r, ACTIF if k == pays else FOND if cle == survol else NUIT, OR if k == pays or cle == survol else FILET)
		if k == pays:
			draw_rect(Rect2(r.position.x + 2, y + 7, 3, 64), OR)
		draw_texture_rect(blason(k), Rect2(169, y + 9, 52, 59), false)
		mot(236, y + 32, TD.NOMS[k], 226, 22, OR if k == pays else TEXTE, "titre")
		mot(236, y + 58, TD.RANGS[k][0], 239, 16, PALE)
		mot(479, y + 45, T.or % TD.RANGS[k][1], 96, 19, TEXTE, "gras", HORIZONTAL_ALIGNMENT_RIGHT)
		i += 1
	gravure()
	var ligne: Array = TD.RANGS[pays]
	mot(660, 458, T.date % TD.CAPITALES[pays].to_upper(), 438, 14, OR, "gras")
	mot(1091, 458, ligne[2], 349, 16, PALE, "gras", HORIZONTAL_ALIGNMENT_RIGHT)
	mot(659, 496, ligne[3], 777, 28, TEXTE, "titre")
	paragraphe(660, 529, ligne[4], 775, 18)
	choix_difficulte()

func compagnie() -> void:
	mot(154, 241, T.carriere, 427, 15, OR, "gras")
	for i in T.capitaine.size():
		var y := 295 + 139 * i
		var l: Array = T.capitaine[i]
		draw_texture_rect(H.signe(l[0]), Rect2(159, y - 23, 36, 36), false, OR)
		mot(220, y, l[1], 370, 23, TEXTE, "titre")
		paragraphe(221, y + 30, l[2], 361, 17)
		if i < 2:
			filet(154, y + 95, 430)
	gravure()
	mot(660, 458, T.date % T.compagnie_libre, 770, 14, OR, "gras")
	mot(659, 496, T.capitaine_titre, 777, 27, TEXTE, "titre")
	paragraphe(660, 529, T.capitaine_texte, 775, 18)
	choix_difficulte()

func choix_difficulte() -> void:
	filet(659, 576, 785)
	mot(659, 620, T.difficulte, 160, 23, TEXTE, "titre")
	for i in Depart.NIVEAUX.size():
		var k: String = Depart.NIVEAUX[i]
		bouton(Rect2(861 + 198 * i, 590, 185, 45), "dif:" + k, T.niveaux[k], difficulte == k)
	paragraphe(660, 664, T.aide_niveaux[difficulte], 776, 16)

func confirmation() -> void:
	zones.clear()
	var libelle: String = T.creer_capitaine if mode == "capitaine" else T.jouer % TD.NOMS[pays]
	mot(154, 756, T.question, 745, 21, OR, "titre")
	mot(154, 785, T.detail, 763, 16, PALE)
	bouton(Rect2(950, 742, 179, 50), "retour", T.annuler, false, 16)
	bouton(Rect2(1144, 742, 301, 50), "valider", libelle, true, 18)

# Gravure du port (puissances) ou du capitaine, comme la V250 ; la boussole
# si l'illustration manque à cette copie.
func gravure() -> void:
	if _port == null:
		_port = illustration("port-1607.jpg")
	if mode == "capitaine" and _capitaine == null:
		_capitaine = illustration("capitaine.png")
	var image := _capitaine if mode == "capitaine" else _port
	var cadre := Rect2(656, 221, 788, 203)
	if image != null:
		var haut := 101 if mode == "capitaine" else 211
		var largeur := image.get_width()
		draw_texture_rect_region(image, cadre, Rect2(0, haut, largeur, largeur * 203.0 / 788))
	else:
		boite(cadre, FOND)
		draw_texture_rect(H.boussole(), Rect2(976, 247, 151, 151), false)
	boite(cadre, Color.TRANSPARENT, BORD, 0)

static var _images := {}

static func illustration(fichier: String) -> Texture2D:
	if _images.has(fichier):
		return _images[fichier]
	var chemins := [ProjectSettings.globalize_path("res://moteur/monde/carte/art/" + fichier),
		OS.get_environment("BNW_MONDE").path_join("carte/art/" + fichier),
		ProjectSettings.globalize_path("res://").path_join("../carte/art/" + fichier)]
	var tex: Texture2D = null
	for c in chemins:
		if c != "" and FileAccess.file_exists(c):
			var im := Image.load_from_file(c)
			if im != null and not im.is_empty():
				im.generate_mipmaps()
				tex = ImageTexture.create_from_image(im)
				break
	_images[fichier] = tex
	return tex

# Écus des cinq puissances, dessinés comme dans la V250.
static func blason(cle: String) -> Texture2D:
	var g = H.gravure()
	if cle == "fra":
		return g.ecu()
	var id := "ecu79_" + cle
	if g.images.has(id):
		return g.images[id]
	var motif := ""
	var fond := "#a13630"
	match cle:
		"ang":
			fond = "#f9ead0"
			motif = '<path stroke="#ac222b" stroke-width="10" d="M32 12V62M10 33H54"/>'
		"esp":
			motif = '<path fill="#fed17a" d="M17 47V26H21V21H25V26H29V17H35V26H39V21H43V26H47V47Z"/><path fill="#7f2527" d="M27 47V39A5 5 0 0 1 37 39V47Z"/>'
		"hol":
			fond = "#da7a34"
			motif = '<path fill="#fff2cb" d="M9 28H55V42H9Z"/><path fill="#224483" d="M10 42H54Q52 56 32 65Q12 56 10 42"/>'
		"por":
			fond = "#f8e9c9"
			motif = '<path fill="none" stroke="#ab282c" stroke-width="5" d="M12 19Q24 19 32 13Q40 19 52 19L50 42Q49 54 32 62Q15 54 14 42Z"/>'
			for p in ["32 24", "22 35", "32 35", "42 35", "32 46"]:
				motif += '<path transform="translate(' + p + ')" fill="#163d79" d="M-4 -5H4V1Q4 4 0 5Q-4 4 -4 1Z"/>'
	var corps := '<path fill="#102536" stroke="#edbd75" stroke-width="2" d="M5 12Q23 14 32 5Q41 14 59 12L57 43Q56 60 32 69Q8 60 7 43Z"/>'
	corps += '<path fill="' + fond + '" stroke="#f7dc99" d="M9 16Q24 17 32 10Q40 17 55 16L53 43Q52 57 32 65Q12 57 11 43Z"/>'
	return g.planche(id, 64, 72, corps + motif)
