extends Control

# Panneau du bas : la liste des armées et flottes du joueur (médaillon aux
# couleurs du camp, effectif, lieu, jours de vivres) et, à côté, le bandeau
# de l'armée choisie ou de l'« Ordre de marche » à confirmer.
# Il ne lit que ce qu'on lui montre et n'agit que par ses deux signaux.

signal choisir(id: String)
signal action(nom: String)   # confirmer, annuler, forcee, halte, suivre, page

const T = preload("res://affichage/textes_ordres.gd").T
const Interface = preload("res://affichage/interface.gd")

const NUIT := Color("09171f")
const FOND := Color("0d202afa")
const OR := Color("e9c184")
const IVOIRE := Color("fff0cd")
const PALE := Color("bfd1cc")
const MER := Color("264b52")
const TRAIT := Color("b294635c")
const MENTHE := Color("a5f6db")
const ROUGE := Color("ffae8c")
const BAS := 830.0          # l'avis de l'interface reste lisible en dessous
const LIGNE := 62.0
const PAR_PAGE := 4

var liste: Array = []
var choisi := ""
var projet := {}
var etat := {}              # {forcee, suivre, titre}
var page := 0
var zones := {}             # clé -> Rect2, refait à chaque dessin
var _survol := ""
var _vu := []

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

func montrer(l: Array, c: String, p: Dictionary, e: Dictionary) -> void:
	var vu := [l, c, p, e]
	if vu != _vu:
		_vu = vu.duplicate(true)
		liste = l
		choisi = c
		projet = p
		etat = e
		if page * PAR_PAGE >= liste.size():
			page = 0
		zones = {}
		for ligne in _lignes():
			zones["a:" + str(ligne[0].id)] = ligne[1]
		queue_redraw()

# Les armées de la page et leur cadre : [[armée, Rect2]].
func _lignes() -> Array:
	var vues := liste.slice(page * PAR_PAGE, (page + 1) * PAR_PAGE)
	var haut := BAS - LIGNE * vues.size()
	var r := []
	for i in vues.size():
		r.append([vues[i], Rect2(30, haut + LIGNE * i - 4, 364, LIGNE - 5)])
	return r

# Seuls les cadres du panneau prennent la souris : le reste de la carte reste cliquable.
func _has_point(p: Vector2) -> bool:
	return cle_sous(p) != ""

func cle_sous(p: Vector2) -> String:
	var fond := ""
	for cle in zones:
		if zones[cle].has_point(p):
			if not cle.begins_with("fond"):
				return cle
			fond = cle
	return fond

func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_MOUSE_EXIT and _survol != "":
		_survol = ""
		queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and cle_sous(e.position) != _survol:
		_survol = cle_sous(e.position)
		queue_redraw()
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		cliquer(cle_sous(e.position))
	if e is InputEventMouseButton:
		accept_event()

func cliquer(cle: String) -> void:
	if cle.begins_with("a:"):
		choisir.emit(cle.substr(2))
	elif cle == "page":
		page = (page + 1) % maxi(1, ceili(liste.size() / float(PAR_PAGE)))
		queue_redraw()
	elif cle != "" and not cle.begins_with("fond"):
		action.emit(cle)

func _draw() -> void:
	zones = {}
	if liste.is_empty():
		return
	var police := ThemeDB.fallback_font
	var vues := _lignes()
	var h := 44.0 + LIGNE * vues.size()
	var r := Rect2(20, BAS - h, 384, h)
	_cadre(r, "fond_liste")
	_mot(police, Vector2(38, r.position.y + 28), str(etat.get("titre", T.armees)), 19, IVOIRE)
	if liste.size() > PAR_PAGE:
		_bouton(police, Rect2(274, r.position.y + 7, 118, 28), "page", T.autres, false)
	for l in vues:
		_ligne(police, l[0], l[1])
	var elu := {}
	for a in liste:
		if a.id == choisi:
			elu = a
	if not projet.is_empty() and not elu.is_empty():
		_ordre(police, elu)
	elif not elu.is_empty():
		_consigne(police, elu)

func _ligne(police: Font, a: Dictionary, r: Rect2) -> void:
	var actif: bool = a.id == choisi
	var cle := "a:" + str(a.id)
	zones[cle] = r
	draw_rect(r, Color("203e4b") if actif else Color("10232e"))
	draw_rect(r, OR if actif else TRAIT, false, 2.0 if actif else 1.0)
	if _survol == cle:
		draw_rect(r, Color("f5e5bb15"))
	_medaillon(Vector2(r.position.x + 30, r.position.y + r.size.y / 2.0), a, actif)
	_mot(police, r.position + Vector2(64, 24), a.nom, 17, IVOIRE, 190)
	var effectif := Interface.nombre(a.hommes) if a.hommes > 0 else ""
	_mot(police, Vector2(r.end.x - 10 - police.get_string_size(effectif, 0, -1, 16).x, r.position.y + 24), effectif, 16, OR)
	var ou: String = T.vers % a.vers if a.vers != "" else (T.a % a.ou if a.ou != "" else
		(T.en_mer if a.genre == "flotte" else T.en_campagne))
	_mot(police, r.position + Vector2(64, 46), "%s   ·   %s" % [ou, a.detail], 14, PALE, 230)
	if a.vivres >= 0:
		var v := T.jours % a.vivres
		_mot(police, Vector2(r.end.x - 10 - police.get_string_size(v, 0, -1, 14).x, r.position.y + 46), v, 14,
			ROUGE if a.vivres < 10 else Color("d6d9ab"))

# Médaillon aux couleurs du camp : l'écu d'une armée, la voile d'une flotte.
func _medaillon(c: Vector2, a: Dictionary, actif: bool) -> void:
	draw_circle(c, 24, Color("a9814b") if actif else Color("68593e"))
	draw_circle(c, 22, Color("e5c892") if actif else Color("bba887"))
	var forme := PackedVector2Array([c + Vector2(-11, -12), c + Vector2(11, -12), c + Vector2(11, 3), c + Vector2(0, 14), c + Vector2(-11, 3)])
	if a.genre == "flotte":
		forme = PackedVector2Array([c + Vector2(-2, -15), c + Vector2(12, 5), c + Vector2(-2, 5)])
		draw_colored_polygon(PackedVector2Array([c + Vector2(-13, 7), c + Vector2(13, 7), c + Vector2(8, 14), c + Vector2(-8, 14)]), a.bord)
	draw_colored_polygon(forme, a.fond)
	draw_polyline(forme + PackedVector2Array([forme[0]]), a.bord, 2.0)

# Bandeau « Ordre de marche » : où, combien de temps, dans quel état on arrive.
func _ordre(police: Font, a: Dictionary) -> void:
	var r := Rect2(416, BAS - 216, 760, 216)
	_cadre(r, "fond_ordre")
	_medaillon(r.position + Vector2(42, 44), a, true)
	_mot(police, r.position + Vector2(80, 30), (T.ordre_de_route if projet.flotte else T.ordre_de_marche) % a.nom.to_upper(), 12, OR)
	var but: String = T.vers % projet.nom
	_mot(police, r.position + Vector2(80, 60), but, 24 if police.get_string_size(but, 0, -1, 24).x <= 420 else 19, IVOIRE, 420)
	if not projet.flotte:
		_bouton(police, Rect2(r.end.x - 252, r.position.y + 18, 234, 40), "forcee",
			T.forcee if projet.forcee else T.normale, projet.forcee)
	var x := [r.position.x + 30, r.position.x + 150, r.position.x + 250, r.position.x + 450, r.position.x + 580]
	var f: int = projet.fatigue
	var valeurs := [T.km % _decimal(projet.km), T.duree % _decimal(projet.jours), projet.arrivee,
		T.fatigue % f if f >= 0 else T.sans_objet, T.jours % projet.vivres if not projet.flotte else T.sans_objet]
	var tons := [IVOIRE, IVOIRE, PALE, ROUGE if f > 70 else (OR if f >= 45 else MENTHE),
		ROUGE if projet.vivres < 0 and not projet.flotte else MENTHE]
	# Une flotte : marges de cale (ou d'eau) et de vivres si tout le trajet se fait au large.
	if projet.flotte and projet.has("marge"):
		valeurs[3] = T.marge % projet.marge
		valeurs[4] = T.marge % projet.marge_vivres
		tons[3] = ROUGE if projet.marge < 0 else MENTHE
		tons[4] = ROUGE if projet.marge_vivres < 0 else MENTHE
	var ligne := Rect2(r.position.x + 18, r.position.y + 96, r.size.x - 36, 34)
	draw_rect(ligne, MER)
	draw_rect(ligne, OR, false, 1.0)
	for i in 5:
		_mot(police, Vector2(x[i], r.position.y + 88), (T.colonnes_flotte if projet.flotte else T.colonnes)[i], 11, PALE)
		_mot(police, Vector2(x[i], r.position.y + 119), valeurs[i], 16, tons[i])
	if not projet.flotte:
		_mot(police, Vector2(r.position.x + 30, r.position.y + 150), T.col_ferme if projet.ferme else T.note, 13,
			ROUGE if projet.ferme else PALE)
	_bouton(police, Rect2(r.position.x + 18, r.end.y - 54, 200, 42), "annuler", T.annuler, false)
	_bouton(police, Rect2(r.position.x + 228, r.end.y - 54, r.size.x - 246, 42), "confirmer",
		T.confirmer_route if projet.flotte else T.confirmer, true)

# Sans projet : rappel du geste, et les trois ordres directs de l'armée choisie.
func _consigne(police: Font, a: Dictionary) -> void:
	var r := Rect2(416, BAS - 62, 760, 62)
	_cadre(r, "fond_ordre")
	var x := r.end.x - 12.0
	var boutons := [["suivre", T.suivre, bool(etat.get("suivre", false))]]
	if a.genre == "armee":
		boutons.append(["forcee", T.forcee, bool(etat.get("forcee", false))])
		boutons.append(["halte", T.halte, false])
	for b in boutons:
		x -= 138.0
		_bouton(police, Rect2(x, r.position.y + 12, 130, 38), b[0], b[1], b[2], 13)
	_mot(police, r.position + Vector2(18, 37), T.consigne, 15, PALE, x - r.position.x - 30)

func _cadre(r: Rect2, cle: String) -> void:
	zones[cle] = r
	draw_rect(r.grow(2), Color(0, 0, 0, 0.35))
	draw_rect(r, FOND)
	draw_rect(r, Color("bd975b"), false, 2.0)
	draw_rect(r.grow(-4), Color("b68b4e52"), false, 1.0)

func _bouton(police: Font, r: Rect2, cle: String, texte: String, actif: bool, corps := 15) -> void:
	zones[cle] = r
	draw_rect(r, Color("7a5a2c") if actif else (MER if _survol == cle else Color("17313c")))
	draw_rect(r, OR if actif or _survol == cle else TRAIT, false, 1.5)
	var l := police.get_string_size(texte, 0, -1, corps).x
	_mot(police, Vector2(r.position.x + (r.size.x - l) / 2.0, r.position.y + r.size.y / 2.0 + corps * 0.36), texte, corps, IVOIRE)

func _mot(police: Font, p: Vector2, texte: String, corps: int, couleur: Color, largeur := -1.0) -> void:
	draw_string(police, p, texte, HORIZONTAL_ALIGNMENT_LEFT, largeur, corps, couleur)

static func _decimal(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")
