extends Control

# Panneau du bas : la liste des armées et flottes du joueur (médaillon aux
# couleurs du camp, effectif, lieu, jours de vivres) et, à côté, le bandeau
# de l'armée choisie ou de l'« Ordre de marche » à confirmer.
# Il ne lit que ce qu'on lui montre et n'agit que par ses deux signaux.

signal choisir(id: String)
signal action(nom: String)   # confirmer, annuler, variante, forcee, halte, suivre, revue, pause, page,
                             # capitale, escadres, grand_large, chantier

const T = preload("res://affichage/textes_ordres.gd").T
const Interface = preload("res://affichage/interface.gd")
const Revue = preload("res://affichage/ecrans/revue_regiments.gd")
const Portraits = preload("res://affichage/portraits.gd")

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
var etat := {}              # {forcee, suivre, pause, titre}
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
		if etat.get("atelier", false) and not liste.is_empty():
			zones["atelier"] = _bouton_atelier()
		queue_redraw()

# « + Régiment · T » en tête de liste (etat_major.gd:496).
func _bouton_atelier() -> Rect2:
	var h := 44.0 + LIGNE * _lignes().size()
	return Rect2(204, BAS - h + 8, 142, 28)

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
	# « + Régiment · T » ouvre l'atelier en tête de liste ; « › » passe à la page suivante (etat_major.gd:496).
	var atelier: bool = etat.get("atelier", false)
	if atelier:
		_bouton(police, _bouton_atelier(), "atelier", T.regiment_atelier, false, 14)
	if liste.size() > PAR_PAGE:
		if atelier:
			_bouton(police, Rect2(350, r.position.y + 8, 42, 28), "page", T.autres_court, false)
		else:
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

# Médaillon : la figurine en uniforme du premier rang, comme sur la carte
# (etat_major.gd, figurine) ; la voile d'une flotte aux couleurs du camp.
func _medaillon(c: Vector2, a: Dictionary, actif: bool) -> void:
	draw_circle(c, 24, Color("a9814b") if actif else Color("68593e"))
	draw_circle(c, 22, Color("e5c892") if actif else Color("bba887"))
	if _figurine(a, c + Vector2(0, 21), 54.0, c):
		return
	var forme := PackedVector2Array([c + Vector2(-11, -12), c + Vector2(11, -12), c + Vector2(11, 3), c + Vector2(0, 14), c + Vector2(-11, 3)])
	if a.genre == "flotte":
		forme = PackedVector2Array([c + Vector2(-2, -15), c + Vector2(12, 5), c + Vector2(-2, 5)])
		draw_colored_polygon(PackedVector2Array([c + Vector2(-13, 7), c + Vector2(13, 7), c + Vector2(8, 14), c + Vector2(-8, 14)]), a.bord)
	draw_colored_polygon(forme, a.fond)
	draw_polyline(forme + PackedVector2Array([forme[0]]), a.bord, 2.0)

# Figurine au repos du premier rang, les pieds en « pied ». Rend faux sans planche.
func _figurine(a: Dictionary, pied: Vector2, largeur: float, ombre := Vector2.INF) -> bool:
	var im: Texture2D = Revue.planche(str(a.get("planche", ""))) if str(a.get("planche", "")) != "" else null
	if im == null:
		return false
	if ombre != Vector2.INF:
		draw_circle(ombre + Vector2(0, 4), 18, Color("79503849"))
	draw_texture_rect_region(im, Rect2(pied.x - largeur * 0.5, pied.y - largeur * 0.9, largeur, largeur), Rect2(16 * 160, 0, 160, 160))
	return true

# Bandeau « Ordre de marche » (etat_major.gd:571-618) : où, à vol d'oiseau, puis une
# ligne par itinéraire (direct ou « Via X », et la variante à comparer) avec distance,
# durée, arrivée, fatigue en barre et vivres ; hors de ses terres, l'avertissement.
func _ordre(police: Font, a: Dictionary) -> void:
	var avec: bool = projet.has("comparaison")
	var h := 300.0 if not projet.flotte else 216.0
	var r := Rect2(416, BAS - h, 760, h)
	_cadre(r, "fond_ordre")
	# La figurine du chef, comme l'ancien bandeau ; la voile pour une flotte.
	if not _figurine(a, r.position + Vector2(44, 66), 58.0):
		_medaillon(r.position + Vector2(42, 44), a, true)
	_mot(police, r.position + Vector2(80, 30), (T.ordre_de_route if projet.flotte else T.ordre_de_marche) % a.nom.to_upper(), 12, OR)
	var but: String = T.vers % projet.nom
	_mot(police, r.position + Vector2(80, 60), but, 24 if police.get_string_size(but, 0, -1, 24).x <= 420 else 19, IVOIRE, 420)
	if not projet.flotte:
		_bouton(police, Rect2(r.end.x - 252, r.position.y + 18, 234, 40), "forcee",
			T.forcee if projet.forcee else T.normale, projet.forcee)
		var note: String = T.vol_oiseau % _decimal(projet.get("ligne", projet.km)) + "     ·     " + \
			(T.ralentie if projet.get("lente", false) else (T.col_ferme if projet.ferme else T.note))
		_mot(police, r.position + Vector2(30, 92), note, 14, OR if projet.get("lente", false) else (ROUGE if projet.ferme else PALE))
	var y0 := r.position.y + (124.0 if not projet.flotte else 96.0)
	var x := [r.position.x + 50, r.position.x + 225, r.position.x + 320, r.position.x + 400, r.position.x + 560, r.position.x + 660]
	# Une flotte : marges de cale (ou d'eau) et de vivres si tout le trajet se fait au large.
	var marges: bool = projet.flotte and projet.has("marge")
	var n := 6 if not projet.flotte or marges else 4
	var titres: Array = T.colonnes if not projet.flotte else T.colonnes_mer + (T.colonnes_marges if marges else [])
	for i in n:
		_mot(police, Vector2(x[i], y0), titres[i], 11, PALE)
	for j in (2 if avec else 1):
		var plan: Dictionary = projet.comparaison if j else projet
		var ligne := Rect2(r.position.x + 30, y0 + 10 + 46 * j, r.size.x - 60, 40)
		if j:
			zones["variante"] = ligne
		draw_rect(ligne, MER if not j or _survol == "variante" else NUIT)
		draw_rect(ligne, OR if not j else TRAIT, false, 1.0)
		var yt := ligne.position.y + 26
		if not projet.flotte:
			draw_circle(Vector2(ligne.position.x + 12, ligne.position.y + 20), 6, MENTHE if not j else OR, not j, -1.0 if not j else 1.3, true)
		var via: String = T.via % plan.via_nom if str(plan.get("via", "")) != "" else T.direct
		var f: int = plan.get("fatigue", -1)
		var ton := ROUGE if f > 70 else (OR if f >= 45 else MENTHE)
		var valeurs := [via, T.km % _decimal(plan.km), T.duree % _decimal(plan.jours), plan.arrivee,
			T.fatigue % f, T.jours % plan.vivres] if not projet.flotte else [T.direct, T.km % _decimal(plan.km),
			T.duree % _decimal(plan.jours), plan.arrivee]
		if projet.flotte and marges:
			valeurs += [T.marge % int(plan.get("marge", projet.marge)), T.marge % int(plan.get("marge_vivres", projet.marge_vivres))]
		for i in n:
			if i == 4 and not projet.flotte:
				_mot(police, Vector2(x[i], yt - 4), valeurs[i], 14, ton)
				draw_rect(Rect2(x[i], yt + 3, 61, 3), Color("536665"))
				draw_rect(Rect2(x[i], yt + 3, 0.61 * clampf(f, 0, 100), 3), ton)
			else:
				var bon: bool = (plan.get("marge" if i == 4 else "marge_vivres", projet.get("marge", 0)) >= 0) if projet.flotte \
					else plan.vivres >= 0
				_mot(police, Vector2(x[i], yt), valeurs[i], 15, (IVOIRE if not j else PALE) if i < 4 else
					(MENTHE if bon else ROUGE), 170 if i == 0 else -1.0)
	if projet.get("etranger", false):
		var risque: String = projet.pays + "   ·   " + (T.ennemi if projet.hostile else T.risque)
		_mot(police, Vector2(r.position.x + 30, r.end.y - 66), risque, 15, ROUGE)
	var bas := Rect2(r.position.x + 18, r.end.y - 54, 200, 42)
	_bouton(police, bas, "annuler", T.annuler, false)
	var x2 := bas.end.x + 10
	if avec:
		_bouton(police, Rect2(x2, bas.position.y, 180, 42), "variante", T.permuter, false)
		x2 += 190
	var confirmer: String = T.confirmer_route if projet.flotte else (T.confirmer_risque if etat.get("avertissement", false) else T.confirmer)
	_bouton(police, Rect2(x2, bas.position.y, r.end.x - 18 - x2, 42), "confirmer", confirmer, true)

# Sans projet : rappel du geste (où va l'armée), puis ses ordres directs, comme
# l'ancien bandeau (etat_major.gd) : Suivre, État ; en marche, Halte, allure et Pause.
func _consigne(police: Font, a: Dictionary) -> void:
	var r := Rect2(416, BAS - 95, 760, 95)
	_cadre(r, "fond_ordre")
	var texte := consigne(a)
	var l := police.get_string_size(texte, 0, -1, 16).x
	_mot(police, Vector2(r.get_center().x - minf(l, r.size.x - 40) / 2.0, r.position.y + 29), texte, 16, IVOIRE, r.size.x - 40)
	var boutons := ordres_directs(a)
	var x := r.position.x + 14.0
	# Portrait gravé du chef (portraits120.gd de l'ancien jeu), en médaillon à gauche.
	var im: Texture2D = Portraits.texture(str(a.chef), str(a.get("pays", ""))) if str(a.get("chef", "")) != "" else null
	if im != null:
		var c := r.position + Vector2(48, 47)
		draw_circle(c, 33, Color("ac8857"))
		draw_texture_rect(im, Rect2(c - Vector2(31, 31), Vector2(62, 62)), false)
		x += 80.0
	for b in boutons:
		_bouton(police, Rect2(x, r.position.y + 44, b[3], 38), b[0], b[1], b[2], 13)
		x += b[3] + 6.0

func consigne(a: Dictionary) -> String:
	return T.consigne_marche % a.vers if a.get("marche", false) and a.vers != "" else T.consigne % a.nom

# [clé, texte, allumé, largeur] des ordres directs de l'armée ou de la flotte choisie.
func ordres_directs(a: Dictionary) -> Array:
	var forcee := bool(etat.get("forcee", false))
	var boutons := [["suivre", T.suivre, bool(etat.get("suivre", false)), 110.0]]
	if a.genre == "armee":
		boutons.append(["revue", T.etat, forcee, 100.0])
		# À l'arrêt : « Préparer la marche vers Paris › » (etat_major.gd:554-557).
		if not a.get("marche", false) and str(etat.get("capitale", "")) != "":
			boutons.append(["capitale", T.vers_capitale % etat.capitale, false, 230.0])
	else:
		# Barre de la flotte de la V250 (marine.gd:615-630) : Escadres, Grand large,
		# puis Halte en route ou Chantier au port, et Pause.
		boutons.append(["escadres", T.escadres, false, 100.0])
		boutons.append(["grand_large", T.grand_large, false, 120.0])
		if a.get("marche", false):
			boutons.append(["halte", T.halte_flotte, false, 120.0])
		elif str(etat.get("chantier", "")) != "":
			boutons.append(["chantier", T.chantier, false, 110.0])
		boutons.append(["pause", T.reprendre if etat.get("pause", false) else T.pause, true, 150.0])
		return boutons
	if a.get("marche", false):
		if a.genre == "armee":
			boutons.append(["halte", T.halte, false, 100.0])
			boutons.append(["forcee", T.normale if forcee else T.forcee, false, 160.0])
		boutons.append(["pause", T.reprendre if etat.get("pause", false) else T.pause, true, 150.0])
	return boutons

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
