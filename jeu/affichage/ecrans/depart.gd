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
const Donnees = preload("res://simulation/donnees.gd")
const Lecture = preload("res://affichage/lecture.gd")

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
const QUEBEC_PRET := true
const VERT := Color("93d9b4")
const TQ = preload("res://affichage/textes_quebec.gd").T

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
		if TD.RANGS.has(p):
			pays = p
		elif pilote.partie_engagee():
			mode = "capitaine"
		difficulte = Depart.difficulte(pilote.partie.monde)

static func puissance(k: String) -> Dictionary:
	return Donnees.lire("puissances").get("puissances", {}).get(k, {})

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
	if mode == "quebec":
		var rq: String = pilote.envoyer("quebec_commencer", {})
		if rq == "":
			pilote.partie.pas()   # Champlain prend sa place sur la carte, même en pause
		if rq != "":
			message = rq
			queue_redraw()
			return
		fermer()
		ouvrir.emit("guide")
		pilote.set_meta("quebec_depart", true)   # le journal centre la carte sur Québec
		return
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
		var k := TD.RANGS.keys()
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
	elif mode == "quebec":
		quebec_depart()
	else:
		compagnie()
	filet(151, 710, 1296)
	if confirmer:
		confirmation()
		return
	bouton(Rect2(151, 742, 236, 50), "retour", T.retour, false, 16)
	var aide: String = T.aide_couronne if mode == "couronne" else TQ.aide_tab if mode == "quebec" else T.aide_capitaine
	centre(787, 773, message if message != "" else aide, 697, 16, SAUMON if message != "" else PALE, "texte")
	bouton(Rect2(1175, 742, 270, 50), "commencer", T.creer if mode == "capitaine" else T.commencer, true, 18)

# Québec guidé, comme la V250 : les cinq étapes, le schéma du fleuve et l'accroche.
func quebec_depart() -> void:
	etapes_quebec(-1)
	fleuve(-1)
	mot(660, 460, TQ.date_depart, 744, 15, OR, "gras")
	mot(659, 503, TQ.titre_depart, 773, 30, TEXTE, "titre")
	paragraphe(660, 541, TQ.texte_depart, 755, 18)
	filet(659, 597, 785)
	paragraphe(660, 634, TQ.aide_depart, 755, 17)

func etapes_quebec(etape: int) -> void:
	mot(154, 241, TQ.cinq, 365, 15, OR, "gras")
	if etape >= 0:
		mot(485, 241, TQ.sur_cinq % mini(5, etape + 1), 96, 16, OR, "gras", HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 5:
		var y := 295 + 84 * i
		var c := VERT if i < etape else OR if i == etape else PALE
		if i == etape:
			boite(Rect2(150, y - 33, 448, 78), ACTIF, BORD)
		if i < 4:
			draw_line(Vector2(188, y + 20), Vector2(188, y + 69), FILET)
		draw_circle(Vector2(188, y + 4), 18, NUIT)
		draw_arc(Vector2(188, y + 4), 18, 0, TAU, 40, c, 1.2, true)
		centre(188, y + 10, "✓" if i < etape else str(i + 1), 32, 16, c)
		mot(222, y, TQ.etapes[i], 361, 18, c if i <= etape else TEXTE, "gras")
		mot(222, y + 26, TQ.sous_titres[i], 361, 16, PALE)

# Carte schématique des étapes, indépendante du champ de vision (V250).
func fleuve(etape: int) -> void:
	boite(Rect2(656, 221, 788, 203), Color("254844"), BORD, 1)
	var rive := PackedVector2Array([Vector2(657, 382), Vector2(761, 355), Vector2(813, 316), Vector2(861, 328), Vector2(928, 306),
		Vector2(970, 313), Vector2(1090, 265), Vector2(1187, 261), Vector2(1233, 222), Vector2(1443, 222), Vector2(1443, 391),
		Vector2(1371, 369), Vector2(1282, 379), Vector2(1216, 355), Vector2(1131, 338), Vector2(1040, 372), Vector2(903, 384),
		Vector2(829, 352), Vector2(780, 386), Vector2(692, 423), Vector2(657, 423)])
	draw_colored_polygon(rive, Color("163449"))
	draw_polyline(rive.slice(0, 9), OR, 1.6, true)
	draw_polyline(rive.slice(10), BORD, 1.5, true)
	for i in 13:
		var x := 1072 + (i * 63) % 354
		var y := 305 + (i * 11) % 27
		draw_line(Vector2(x, y), Vector2(x + 11, y - 3), Color("9baea958"), 1, true)
	draw_dashed_line(Vector2(819, 333), Vector2(1216, 284), OR, 1.5, 6)
	var places := [[813, 320], [935, 308], [1172, 261]]
	for i in 3:
		var pos := Vector2(places[i][0], places[i][1])
		draw_circle(pos, 8, NUIT, true, -1, true)
		draw_circle(pos, 5, OR, true, -1, true)
		centre(pos.x, pos.y - 17, TQ.lieux[i], 126, 17, TEXTE, "titre")
	draw_texture_rect(H.boussole(), Rect2(1332, 234, 82, 82), false)
	mot(681, 250, TQ.schema[0], 265, 13, OR, "gras")
	mot(829, 406, TQ.schema[1], 367, 15, PALE)
	mot(1248, 344, TQ.schema[2], 176, 17, TEXTE, "titre")
	if etape >= 2:
		draw_texture_rect(H.signe("marine"), Rect2(1096, 294, 32, 32), false, VERT)

func couronnes() -> void:
	mot(154, 241, T.choisir, 360, 15, OR, "gras")
	mot(494, 241, T.tresor, 90, 14, PALE, "gras", HORIZONTAL_ALIGNMENT_RIGHT)
	var i := 0
	for k in TD.RANGS:
		var cle: String = "pays:" + k
		var r := Rect2(151, 257 + 87 * i, 447, 78)
		var y := r.position.y
		zones[cle] = r
		boite(r, ACTIF if k == pays else FOND if cle == survol else NUIT, OR if k == pays or cle == survol else FILET)
		if k == pays:
			draw_rect(Rect2(r.position.x + 2, y + 7, 3, 64), OR)
		draw_texture_rect(H.blason(k), Rect2(169, y + 9, 52, 59), false)
		mot(236, y + 32, str(puissance(k).get("nom", k)), 226, 22, OR if k == pays else TEXTE, "titre")
		mot(236, y + 58, TD.RANGS[k][0], 239, 16, PALE)
		mot(479, y + 45, T.or % int(puissance(k).get("tresor", 0)), 96, 19, TEXTE, "gras", HORIZONTAL_ALIGNMENT_RIGHT)
		i += 1
	gravure()
	var ligne: Array = TD.RANGS[pays]
	mot(660, 458, T.date % str(Lecture.lieu(str(puissance(pays).get("capitale", ""))).get("nom", "")).to_upper(), 438, 14, OR, "gras")
	mot(1091, 458, ligne[1], 349, 16, PALE, "gras", HORIZONTAL_ALIGNMENT_RIGHT)
	mot(659, 496, ligne[2], 777, 28, TEXTE, "titre")
	paragraphe(660, 529, ligne[3], 775, 18)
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
	var libelle: String = T.creer_capitaine if mode == "capitaine" else TQ.commencer if mode == "quebec" \
		else T.jouer % str(puissance(pays).get("nom", pays))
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
