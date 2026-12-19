extends Control

# Revue des troupes plein écran (touche I), reprise de jeu/revue.gd (V250) :
# en tête le blason, la date, l'effectif, le moral et les vivres ; à gauche les
# rangs filtrés par corps (Tab, Maj+Tab) avec leur allure en km par jour, à
# parcourir (↑ ↓, PgUp PgDn, molette) ; à droite la parade du régiment choisi,
# la fatigue de la colonne (repère à 70), les deux allures et la halte.
# Lit l'état par lecture_revue.complete, agit par pilote.essayer.

signal ferme

const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_revue.gd").T
const LR = preload("res://affichage/lecture_revue.gd")
const TC = preload("res://affichage/textes_marche_ordres.gd").T
const Grille = preload("res://affichage/ecrans/revue_regiments.gd")
const PAGE := 8
const COULEURS := [Color("f1c376"), Color("f7d999"), Color("9bdec6"), Color("dba3a1")]
const CORPS := ["", "pied", "cheval", "artillerie"]
const PALE := Color("bfd1cc")
const ROUGE := Color("ffa486")

var pilote             # fourni par la scène
var armee := ""        # armée passée en revue
var u := {}            # dernière lecture
var filtre := 0
var index := -1
var page := 0
var zones := {}
var _survol := ""
var _attente := 0.0
var _gravure := preload("res://gravures.gd").new()

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	relire()

func relire() -> void:
	if pilote == null or armee == "":
		return
	u = LR.complete(pilote.partie.monde, pilote.joueur, armee)
	if u.is_empty():
		fermer()
		return
	var liste := groupe(filtre)
	if liste.is_empty():
		filtre = 0
		liste = groupe(0)
	if not index in liste:
		index = liste[0] if not liste.is_empty() else -1
	page = maxi(0, floori(liste.find(index) / float(PAGE)))
	queue_redraw()

func _process(dt: float) -> void:
	_attente -= dt
	if _attente <= 0.0:
		_attente = 0.5
		relire()

func fermer() -> void:
	ferme.emit()
	queue_free()

# Indices des rangs du corps k (0 : tous).
func groupe(k: int) -> Array:
	var rangs: Array = u.get("rangs", [])
	return range(rangs.size()).filter(func(i): return k == 0 or rangs[i].famille == CORPS[k])

# ---- Entrées ----

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed:
		return
	match e.keycode:
		KEY_ESCAPE, KEY_I: fermer()
		KEY_TAB:
			for k in range(1, 4):
				var n := posmod(filtre + k * (-1 if e.shift_pressed else 1), 4)
				if not groupe(n).is_empty():
					agir("corps:%d" % n)
					break
		KEY_UP: agir("haut")
		KEY_DOWN: agir("bas")
		KEY_PAGEUP: agir("moins")
		KEY_PAGEDOWN: agir("plus")
		KEY_Q: agir("forcee" if not u.get("forcee", false) else "normale")
		KEY_H: agir("halte")
		_: return
	get_viewport().set_input_as_handled()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and cle_sous(e.position) != _survol:
		_survol = cle_sous(e.position)
		queue_redraw()
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT: agir(cle_sous(e.position))
			MOUSE_BUTTON_WHEEL_UP: agir("haut")
			MOUSE_BUTTON_WHEEL_DOWN: agir("bas")
	accept_event()

func cle_sous(p: Vector2) -> String:
	for cle in zones:
		if zones[cle].has_point(p):
			return cle
	return ""

# Un geste de la revue ; rend le refus d'un ordre ("" sinon).
func agir(cle: String) -> String:
	if cle.begins_with("corps:"):
		var k := cle.get_slice(":", 1).to_int()
		if not groupe(k).is_empty():
			filtre = k
			index = -1
	elif cle.begins_with("rang:"):
		index = cle.get_slice(":", 1).to_int()
	elif cle in ["plus", "moins", "haut", "bas"]:
		var liste := groupe(filtre)
		if not liste.is_empty():
			var pas := (PAGE if cle in ["plus", "moins"] else 1) * (1 if cle in ["plus", "bas"] else -1)
			index = liste[clampi(liste.find(index) + pas, 0, liste.size() - 1)]
	elif cle == "retour":
		fermer()
		return ""
	elif cle == "camp" and pilote != null:
		var r: String = pilote.essayer("camper", {"armee": armee})
		relire()
		return r
	elif cle in ["normale", "forcee", "halte"] and pilote != null:
		var r: String = pilote.essayer("halte", {"armee": armee}) if cle == "halte" \
			else pilote.essayer("marche_forcee", {"armee": armee, "oui": cle == "forcee"})
		relire()
		return r
	relire()
	return ""

# ---- Dessin ----

func _draw() -> void:
	zones = {}
	if u.is_empty():
		return
	var gras := H.police("gras")
	var titre := H.police("titre")
	draw_rect(Rect2(0, 0, 1600, 900), Color("031016bc"))
	H.ecrin(self, Rect2(174, 48, 1252, 804))
	var blason: Texture2D = _gravure.enseigne(u.camp) if u.camp in ["fra", "ang", "esp", "hol", "por"] else _gravure.ecu()
	draw_texture_rect(blason, Rect2(207, 76, 62, 56) if blason != _gravure.ecu() else Rect2(207, 69, 62, 70), false)
	var ou: String = T.revue_vers % u.vers if u.en_marche and u.vers != "" else (u.ou if u.ou != "" else T.revue_campagne)
	_mot(gras, Vector2(283, 92), T.revue_titre % u.date.to_upper(), 14, H.OR)
	_mot(titre, Vector2(282, 132), "%s    ·    %s" % [u.nom, ou], 29, H.IVOIRE, 530)
	for info in [[906, T.revue_effectif, _nombre(u.hommes)], [1066, T.revue_moral, "%d / 100" % u.moral],
			[1245, T.revue_vivres, "%d j" % u.vivres]]:
		_centre(gras, Vector2(info[0], 94), info[1], 13, H.OR)
		_centre(titre, Vector2(info[0], 128), info[2], 23, H.IVOIRE)
	_bouton(Rect2(1344, 79, 43, 43), "retour", "×", false, 23)
	H.filet(self, Vector2(210, 153), 1178)
	draw_line(Vector2(820, 175), Vector2(820, 814), H.TRAIT)
	_tableau(gras, titre)
	if index >= 0:
		var r: Dictionary = u.rangs[index]
		_parade(r)
		_mot(titre, Vector2(856, 352), r.nom, 23, H.IVOIRE, 400)
		_mot(gras, Vector2(1335, 351), T.revue_numero % (index + 1), 16, H.OR, -1, HORIZONTAL_ALIGNMENT_RIGHT)
		_mot(H.police("texte"), Vector2(857, 380), T.revue_rang % [_nombre(r.hommes), _nombre(r.plein), int(r.kmj)], 16, PALE)
	H.filet(self, Vector2(856, 400), 530)
	var f: float = u.fatigue
	var ton: Color = Color("9bdec6") if f < 45 else (H.OR if f <= 70 else ROUGE)
	_mot(gras, Vector2(856, 432), T.revue_fatigue, 14, H.OR)
	_mot(gras, Vector2(1386, 432), "%d / 100" % roundi(f), 17, ton, -1, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(856, 448, 530, 7), H.MER)
	draw_rect(Rect2(856, 448, 530 * clampf(f / 100.0, 0, 1), 7), ton)
	draw_rect(Rect2(1227, 444, 2, 15), H.IVOIRE)
	_mot(H.police("texte"), Vector2(856, 483), T.fatigue_lente, 16, PALE)
	for i in 2:
		var x := 856 + 270 * i
		_bouton(Rect2(x, 507, 260, 43), ["normale", "forcee"][i], [T.revue_normale, T.revue_forcee][i], u.forcee == bool(i), 17)
		_mot(H.police("texte"), Vector2(x + 5, 581), [T.revue_normale_1, T.revue_forcee_1][i], 15, H.IVOIRE)
		_mot(H.police("texte"), Vector2(x + 5, 606), [T.revue_normale_2, T.revue_forcee_2][i], 15, PALE)
	H.filet(self, Vector2(856, 630), 530)
	_mot(gras, Vector2(856, 660), T.revue_repos_titre, 14, H.OR)
	var repos: String = T.revue_repos_marche if u.en_marche else T.revue_repos % u.repos
	if not u.en_marche:     # camp fortifié (revue.gd de la V250)
		repos = {"travaux": TC.repos_travaux, "pret": TC.repos_pret}.get(u.get("camp_fortifie", ""),
			TC.repos_possible if u.get("camp_possible", false) else repos)
	draw_multiline_string(H.police("texte"), Vector2(856, 692), repos, HORIZONTAL_ALIGNMENT_LEFT, 525, 17, 3, H.IVOIRE)
	if u.en_marche:
		_bouton(Rect2(856, 757, 255, 54), "halte", T.revue_halte, false, 16)
	elif u.get("camp_possible", false):
		_bouton(Rect2(856, 757, 255, 54), "camp", TC.camp, false, 16)
	_bouton(Rect2(1123, 757, 263, 54), "retour", T.revue_retour, true, 16)

# Rangs de la page, filtres des corps, part de l'effectif (revue.gd, tableau).
func _tableau(gras: Font, titre: Font) -> void:
	var liste := groupe(filtre)
	for k in 4:
		var r := Rect2(211 + 146 * k, 178, 139, 37)
		var t := "%s  %d" % [T.revue_corps[k], groupe(k).size()]
		if groupe(k).is_empty():
			_centre(gras, r.get_center() + Vector2(0, 5), t, 14, Color("7d98a0"))
		else:
			_bouton(r, "corps:%d" % k, t, k == filtre, 14)
	for c in [[224, T.revue_col_rang], [325, T.revue_col_regiment], [595, T.revue_col_hommes], [699, T.revue_col_km]]:
		_mot(gras, Vector2(c[0], 245), c[1], 12, H.OR)
	var lent := 99.0
	for i in groupe(0):
		lent = minf(lent, float(u.rangs[i].kmj))
	for n in range(page * PAGE, mini((page + 1) * PAGE, liste.size())):
		var id: int = liste[n]
		var rg: Dictionary = u.rangs[id]
		var cle := "rang:%d" % id
		var r := Rect2(211, 256 + n % PAGE * 56, 577, 52)
		var actif := id == index
		zones[cle] = r
		draw_style_box(H.boite(Color("284854") if actif else (H.MER if _survol == cle else Color("142c37")), H.OR if actif else H.TRAIT, 4), r)
		var y := r.position.y
		_centre(gras, Vector2(241, y + 32), "%02d" % (id + 1), 15, H.OR if actif else PALE)
		_figurine(rg, Vector2(291, y + 47), 50.0, 16)
		_mot(titre, Vector2(325, y + 32), rg.nom, 17, H.IVOIRE, 221)
		_centre(gras, Vector2(623, y + 31), _nombre(rg.hommes), 16, H.IVOIRE)
		draw_line(Vector2(588, y + 40), Vector2(658, y + 40), H.NUIT, 3)
		draw_line(Vector2(588, y + 40), Vector2(588 + 70 * clampf(float(rg.hommes) / maxf(1.0, rg.plein), 0, 1), y + 40),
			COULEURS[CORPS.find(rg.famille)], 3)
		var le_plus_lent: bool = float(rg.kmj) <= lent
		_centre(gras, Vector2(729, y + 32), str(int(rg.kmj)), 17, H.OR if le_plus_lent else PALE)
		if le_plus_lent:
			H.losange(self, Vector2(758, y + 26), H.OR, 3.5)
	if mini(liste.size() - page * PAGE, PAGE) <= 5:
		draw_style_box(H.boite(Color("122a33"), H.TRAIT), Rect2(211, 546, 577, 148))
		_mot(gras, Vector2(228, 574), T.effectif, 13, H.OR)
		var x := 228.0
		for i in range(1, 4):
			var h := int(u.corps.get(CORPS[i], 0))
			var l := 542.0 * h / maxf(1, u.total)
			if l > 0:
				draw_rect(Rect2(x, 589, l, 10), COULEURS[i])
				x += l
			var ancre := 231.0 + (i - 1) * 184.0
			H.losange(self, Vector2(ancre, 626), COULEURS[i], 4)
			_mot(gras, Vector2(ancre + 12, 631), T.revue_corps[i], 15, PALE)
			_mot(titre, Vector2(ancre + 12, 668), _nombre(h), 23, H.IVOIRE)
			_mot(gras, Vector2(ancre + 88, 668), ("%.1f %%" % (100.0 * h / maxf(1, u.total))).replace(".", ","), 15, COULEURS[i])
	var total := 0
	for id in liste:
		total += int(u.rangs[id].hommes)
	_mot(gras, Vector2(214, 731), T.regiments % [liste.size(), _nombre(total)], 16, PALE)
	if liste.size() > PAGE:
		_bouton(Rect2(638, 708, 42, 33), "moins", "‹", false, 19)
		_centre(gras, Vector2(711, 731), "%d / %d" % [page + 1, ceili(liste.size() / float(PAGE))], 15, H.IVOIRE)
		_bouton(Rect2(746, 708, 42, 33), "plus", "›", false, 19)
	H.losange(self, Vector2(218, 771), H.OR, 4)
	_mot(H.police("texte"), Vector2(232, 776), T.revue_allure_base, 15, PALE)
	_mot(gras, Vector2(213, 807), T.revue_touches, 14, H.OR)

# Parade : horizon gravé, enseigne au vent, le régiment au pas (revue.gd, parade).
func _parade(r: Dictionary) -> void:
	var p := Vector2(856, 173)
	draw_style_box(H.boite(H.NUIT, H.CUIVRE, 2), Rect2(p - Vector2.ONE, Vector2(532, 147)))
	draw_rect(Rect2(p, Vector2(530, 145)), Color("ebcd91"))
	draw_circle(p + Vector2(408, 45), 30, Color("fff2bd"))
	for c in [[Color("b8a570"), [0, 49, 56, 65, 120, 51, 198, 70, 302, 56, 344, 66, 395, 54, 530, 39]],
			[Color("86834e"), [0, 80, 95, 64, 189, 87, 300, 90, 398, 80, 472, 65, 530, 78]],
			[Color("b2a059"), [0, 87, 145, 108, 260, 93, 400, 99, 530, 97]],
			[Color("d4ad6d"), [0, 108, 120, 94, 250, 111, 400, 104, 530, 102]]]:
		var pts := PackedVector2Array()
		for i in range(0, c[1].size(), 2):
			pts.append(p + Vector2(c[1][i], c[1][i + 1]))
		pts.append(p + Vector2(530, 145))
		pts.append(p + Vector2(0, 145))
		draw_colored_polygon(pts, c[0])
	for i in 18:
		var x := float(i * 37 % 530)
		var base := p + Vector2(x, 97 - i * 7 % 18)
		draw_colored_polygon(PackedVector2Array([base + Vector2(-6, 0), base + Vector2(0, -(9 + i * 13 % 9)), base + Vector2(7, 0)]), Color("575934"))
	var hampe := p + Vector2(42, 11)
	draw_line(hampe, hampe + Vector2(0, 110), Color("553322"), 3.0, true)
	draw_circle(hampe, 4, Color("89603b"))
	if u.camp in ["fra", "ang", "esp", "hol", "por"]:
		draw_texture_rect(_gravure.enseigne(u.camp), Rect2(hampe + Vector2(0, 4), Vector2(86, 43)), false)
	var cav: bool = r.famille == "cheval"
	var nombre := 3 if cav else (2 if r.famille == "artillerie" else 6)
	for i in nombre:
		var pos := p + Vector2(272 + (i - (nombre - 1) * 0.5) * (106 if cav else (144 if nombre == 2 else 56)), 120 + (i % 2) * 7)
		_figurine(r, pos, 126.0 if cav else 119.0, i * 2)

# Figurine d'une planche (art_militaire/), ombre au sol ; l'artillerie en petit canon.
func _figurine(r: Dictionary, pos: Vector2, largeur: float, pose: int) -> void:
	draw_set_transform(pos, 0, Vector2(1, 0.25))
	draw_circle(Vector2.ZERO, largeur * 0.22, Color("45251985"))
	draw_set_transform(Vector2.ZERO)
	var im: Texture2D = Grille.planche(str(u.get("prefixe", "")) + str(r.planche)) if r.planche != "" else null
	if im != null:
		draw_texture_rect_region(im, Rect2(pos.x - largeur * 0.5, pos.y - largeur * 0.9, largeur, largeur), Rect2(pose * 160, 0, 160, 160))
	else:
		var k := largeur / 60.0
		draw_line(pos + Vector2(-14, -6) * k, pos + Vector2(12, -14) * k, Color("3b3127"), 5 * k, true)
		draw_circle(pos + Vector2(-6, -2) * k, 6 * k, Color("7a5a35"), false, 2.5 * k, true)
		draw_circle(pos + Vector2(6, -2) * k, 6 * k, Color("7a5a35"), false, 2.5 * k, true)

func _bouton(r: Rect2, cle: String, texte: String, actif: bool, corps := 15) -> void:
	zones[cle] = r
	draw_style_box(H.boite(Color("e9c184") if actif else (H.MER if _survol == cle else Color("17313c")), H.OR if actif or _survol == cle else H.TRAIT, 4), r)
	_centre(H.police("gras"), r.get_center() + Vector2(0, corps * 0.36), texte, corps, H.NUIT if actif else H.IVOIRE)

func _mot(police: Font, p: Vector2, texte: String, corps: int, ton: Color, largeur := -1.0, aligne := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if aligne == HORIZONTAL_ALIGNMENT_RIGHT:
		p.x -= police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	draw_string(police, p, texte, HORIZONTAL_ALIGNMENT_LEFT, largeur, corps, ton)

func _centre(police: Font, p: Vector2, texte: String, corps: int, ton: Color) -> void:
	var l := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	draw_string(police, Vector2(p.x - l / 2.0, p.y), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, ton)

static func _nombre(v) -> String:
	return preload("res://affichage/interface.gd").nombre(v)
