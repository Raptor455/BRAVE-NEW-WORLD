extends Control

# Écran de bataille : une bataille de la partie, en petits carrés, nord en haut,
# sur le terrain du lieu (sol, collines, bois), avec l'enseigne de chaque régiment,
# la liste des régiments, la mini-carte et le rapport final. Le dessin vient de
# l'ancien écran (jeu/bataille.gd) par bataille_dessin.gd et bataille_panneau.gd. Il ne fait que lire l'instance (simulation/bataille.gd) ;
# tant qu'il est ouvert sur une bataille en cours, le pilote ralentit la campagne
# à un pas par seconde (dix secondes de bataille) pour qu'on puisse la suivre.
# La scène demande en_cours() à chaque image pour régler ce ralenti. Les positions
# sont lissées entre deux pas. Fermer l'écran laisse la bataille finir d'elle-même.

signal ferme

const Lecture = preload("res://affichage/lecture.gd")
const Types = preload("res://simulation/bataille_types.gd")
const T = preload("res://affichage/textes.gd").T
const Interface = preload("res://affichage/interface.gd")
const LectureBataille = preload("res://affichage/lecture_bataille.gd")
const Dessin = preload("res://affichage/ecrans/bataille_dessin.gd")
const Panneau = preload("res://affichage/ecrans/bataille_panneau.gd")
const Commande = preload("res://affichage/ecrans/bataille_commande.gd")
const Ordres = preload("res://simulation/bataille_ordres.gd")
const TB = preload("res://affichage/ecrans/textes_bataille.gd").T

const HAUT := 52.0
const TAILLE := Vector2(1600, 900)
const CUIR := Color("2a1c12")
const OR := Color("c9a24a")
const PAPIER := Color("f1e2c0")
const BANDEAU := 92.0
const VOLET := 316.0           # largeur du volet des régiments, à droite
const SQ := 16.0
const LARGEUR_MIN := 700.0     # mètres montrés au moins, en largeur
const ECART_MAX := 600.0

var pilote            # fourni par la scène
var cle := ""         # bataille regardée (Lecture.cle_bataille)
var _inst := {}       # dernière instance lue (gardée pour la montrer finie)
var _issue := {}      # entrée du journal une fois la bataille finie
var _suivie := false  # la bataille est encore en cours
var _camps := ["", ""]
var _lieu := ""
var _couleurs := [[Color("255aab"), PAPIER], [Color("a13b33"), PAPIER]]
var _avant := {}      # id de carré -> [x, y, ang] au pas précédent
var _apres := {}
var _t_lu := -1.0
var _depuis := 0.0
var _intervalle := 1.0
var _vue := Rect2(950, 600, 1500, 840)
var _vue_cible := Rect2()
var notre := 0        # camp suivi dans le volet : celui du joueur, sinon le premier
var joueur_camp := -1 # camp que le joueur commande ici, -1 s'il regarde
var regs := []        # régiments du camp suivi (LectureBataille.regiments)
var selection := []   # régiments choisis (numéro « reg »)
var survol_reg := -1  # régiment sous la souris, des deux camps
var _regs := [[], []]
var _sol: Texture2D
var panneau: Panneau
var cmd: Commande
var bouton_commandement: Button
var conseil: Control        # conseil de combat, montré à l'ouverture
var _libre := false   # la vue ne suit plus la bataille (molette, clic central) ; F la rend
var _glisse := false
var _pause_conseil := false   # le conseil a mis la partie en pause
static var _conseils := {}      # batailles dont le conseil a déjà été tenu
var titre: Label
var sous_titre: Label
var forces: Label

func _ready() -> void:
	position = Vector2(0, HAUT)
	size = Vector2(TAILLE.x, TAILLE.y - HAUT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var bandeau := Panel.new()
	bandeau.position = Vector2.ZERO
	bandeau.size = Vector2(TAILLE.x, BANDEAU)
	bandeau.add_theme_stylebox_override("panel", Interface._style(CUIR, OR, 0, 0, 0, 2))
	add_child(bandeau)
	titre = _texte(24, OR, Vector2(20, 6))
	sous_titre = _texte(18, PAPIER, Vector2(20, 38))
	forces = _texte(17, PAPIER, Vector2(20, 62))
	panneau = Panneau.new()
	panneau.ecran = self
	panneau.position = Vector2(TAILLE.x - VOLET, BANDEAU)
	panneau.size = Vector2(VOLET, size.y - BANDEAU)
	add_child(panneau)
	var fermer := Button.new()
	fermer.text = T.bataille_fermer
	fermer.tooltip_text = T.bataille_fermer_aide
	fermer.position = Vector2(TAILLE.x - 250, 24)
	fermer.custom_minimum_size = Vector2(230, 44)
	fermer.focus_mode = Control.FOCUS_NONE
	fermer.add_theme_font_size_override("font_size", 18)
	fermer.add_theme_stylebox_override("normal", Interface._style(Color("4a3220"), OR, 1, 1, 1, 1))
	fermer.add_theme_stylebox_override("hover", Interface._style(Color("4a3220").lightened(0.15), OR, 1, 1, 1, 1))
	fermer.add_theme_color_override("font_color", PAPIER)
	fermer.pressed.connect(_fermer)
	add_child(fermer)
	cmd = Commande.new(self)
	bouton_commandement = fermer.duplicate()
	bouton_commandement.position = Vector2(TAILLE.x - 540, 24)
	bouton_commandement.custom_minimum_size = Vector2(270, 44)
	bouton_commandement.pressed.connect(cmd.basculer_commandement)
	bouton_commandement.visible = false
	add_child(bouton_commandement)
	_lire()
	_vue = _vue_cible

# Vrai tant que la bataille regardée se joue encore : la scène ralentit alors la campagne.
func en_cours() -> bool:
	return _suivie

func _fermer() -> void:
	ferme.emit()
	queue_free()

func _texte(taille: int, couleur: Color, p: Vector2) -> Label:
	var l := Label.new()
	l.position = p
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	add_child(l)
	return l

func _process(dt: float) -> void:
	_depuis += dt
	_lire()
	_survol()
	cmd.avis_t -= dt
	cmd.marque_t += dt
	_boutons()
	_vue = Rect2(_vue.position.lerp(_vue_cible.position, minf(1.0, dt * 1.5)),
		_vue.size.lerp(_vue_cible.size, minf(1.0, dt * 1.5)))
	queue_redraw()

func _monde():
	return pilote.partie.monde if pilote != null else null

# Relit la bataille : en cours, ou finie (au journal).
func _lire() -> void:
	var m = _monde()
	if m == null:
		return
	var trouvee := false
	for e in Lecture.batailles(m):
		if e.cle == cle:
			trouvee = true
			_inst = e.inst
			_camps = e.camps
			_lieu = e.lieu
			# Lu une fois : une armée dissoute en cours de combat ne change pas de camp suivi.
			if _regs[0].is_empty() and _regs[1].is_empty():
				joueur_camp = LectureBataille.camp_du_joueur(m, _inst, pilote.joueur)
				notre = maxi(joueur_camp, 0)
	_suivie = trouvee
	if not trouvee and _issue.is_empty() and not _inst.is_empty():
		for j in Lecture.Bataille.journal(m):
			if Lecture.cle_bataille(j) == cle:
				_issue = j
	if _inst.is_empty():
		return
	for i in 2:
		_couleurs[i] = Lecture.couleurs_du_camp(m, _camps[i])
	if _couleurs[0][0].is_equal_approx(_couleurs[1][0]):
		_couleurs[1] = [Color("a13b33"), PAPIER]
	var b: Dictionary = _inst.b
	# Pendant le placement, le temps ne court pas mais les carrés bougent : relire à chaque image.
	if float(b.temps) != _t_lu or Ordres.en_placement(_inst):
		if _t_lu >= 0.0:
			_intervalle = clampf(_depuis, 0.05, 2.0)
		_t_lu = float(b.temps)
		_depuis = 0.0
		_avant = _apres
		_apres = {}
		for u in b.carres:
			_apres[int(u.id)] = [float(u.x), float(u.y), float(u.ang)]
		_cadrer(b)
		_regs = [LectureBataille.regiments(_inst, 0), LectureBataille.regiments(_inst, 1)]
		regs = _regs[notre]
	if _sol == null:
		_sol = Dessin.sol(hash(cle))
	_textes(m, b)

# Cadre la vue sur le gros des carrés encore en ligne (les égarés à plus de
# 600 m du centre n'élargissent pas la vue), au rapport de l'écran.
func _cadrer(b: Dictionary) -> void:
	var points := []
	var somme := Vector2.ZERO
	for u in b.carres:
		if u.mort or u.sorti or u.deroute:
			continue
		var p := Vector2(float(u.x), float(u.y))
		points.append(p)
		somme += p
	if points.is_empty():
		return
	var centre := somme / points.size()
	var r := Rect2(centre, Vector2.ZERO)
	for p in points:
		if p.distance_to(centre) < ECART_MAX:
			r = r.expand(p)
	r = r.grow(160.0)
	var zone := _zone()
	var rapport := zone.size.x / zone.size.y
	var w := maxf(maxf(r.size.x, r.size.y * rapport), LARGEUR_MIN)
	var h := w / rapport
	if not _libre:
		_vue_cible = Rect2(r.get_center() - Vector2(w, h) / 2.0, Vector2(w, h))

func _hommes(b: Dictionary, camp: int) -> int:
	var n := 0.0
	for u in b.carres:
		if int(u.camp) == camp and not u.mort and not u.sorti:
			n += float(u.hommes)
	return roundi(n)

func _textes(m, b: Dictionary) -> void:
	var noms := [Lecture.nom_du_camp(m, _camps[0]), Lecture.nom_du_camp(m, _camps[1])]
	titre.text = T.bataille_titre % _lieu if _lieu != "" else T.bataille_titre_sans_lieu
	sous_titre.text = T.bataille_camps % [noms[0], noms[1], _duree(float(b.temps))]
	var pays := str(b.terrain.get("pays", ""))
	if TB.pays.has(pays):
		sous_titre.text += "   ·   " + TB.pays[pays]
	var eng: Array = _inst.get("engages", [0, 0])
	forces.text = T.bataille_forces % [noms[0], Interface.nombre(_hommes(b, 0)), Interface.nombre(eng[0]),
		noms[1], Interface.nombre(_hommes(b, 1)), Interface.nombre(eng[1])]

static func _duree(s: float) -> String:
	var t := roundi(s)
	return T.bataille_duree % [t / 60, t % 60]

# Fermer l'écran (bouton, Échap, B) sans rendre la main laisserait les régiments
# sans ordres : l'IA reprend, et la pause du conseil est levée.
func _exit_tree() -> void:
	_fermer_conseil()
	if commande_en_cours():
		cmd.envoyer("commandement", {"mode": "auto"})

# ---- Commandement ----

func commande_en_cours() -> bool:
	return joueur_camp >= 0 and _issue.is_empty() and _suivie and Ordres.commande(_inst, joueur_camp)

func armee_du_joueur() -> String:
	return str(_inst.ids[joueur_camp][0]) if joueur_camp >= 0 else ""

func feu_choisi() -> String:
	for u in _inst.b.carres:
		if int(u.reg) in selection and str(u.feu) != "":
			return str(u.feu)
	return "roul"

func metres(p: Vector2) -> Vector2:
	var zone := _zone()
	return _vue.position + (p - zone.position) / zone.size * _vue.size

# Carré vivant d'un camp sous le point p (écran), -1 sinon.
func carre_sous(p: Vector2, camp: int) -> int:
	var limite := maxf(12.0, SQ * _echelle())
	var choix := -1
	var a := clampf(_depuis / _intervalle, 0.0, 1.0)
	for u in _inst.b.carres:
		if u.mort or u.sorti or int(u.camp) != camp:
			continue
		var d: float = _position(u, a)[0].distance_to(p)
		if d < limite:
			limite = d
			choix = int(u.id)
	return choix

func reg_sous(p: Vector2, camp: int) -> int:
	var c := carre_sous(p, camp)
	return int(_inst.b.carres[c].reg) if c >= 0 and not _inst.b.carres[c].deroute else -1

func regs_dans(r: Rect2) -> Array:
	var liste := []
	var a := clampf(_depuis / _intervalle, 0.0, 1.0)
	for u in _inst.b.carres:
		if int(u.camp) == notre and not (u.mort or u.sorti or u.deroute) and r.has_point(_position(u, a)[0]) and not int(u.reg) in liste:
			liste.append(int(u.reg))
	return liste

func _gui_input(e: InputEvent) -> void:
	if _vue_libre(e):
		accept_event()
		return
	if _zone().has_point(get_local_mouse_position()) or e is InputEventMouseButton and not e.pressed:
		if cmd.souris(e):
			accept_event()

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if e.keycode == KEY_F and not e.ctrl_pressed:
		_libre = false
		_t_lu = -1.0
		get_viewport().set_input_as_handled()
	elif cmd.touche(e):
		get_viewport().set_input_as_handled()

func en_placement() -> bool:
	return commande_en_cours() and Ordres.en_placement(_inst, joueur_camp)

# Molette : zoom autour du point visé ; clic central tenu : la vue glisse.
func _vue_libre(e: InputEvent) -> bool:
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if not e.pressed or not _zone().has_point(e.position):
			return true
		var k := 1.0 / 1.2 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.2
		var w := clampf(_vue_cible.size.x * k, 220.0, 4800.0)
		k = w / _vue_cible.size.x
		var p := metres(e.position)
		_vue_cible = Rect2(p + (_vue_cible.position - p) * k, _vue_cible.size * k)
		_libre = true
		return true
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_MIDDLE:
		_glisse = e.pressed
		return true
	if e is InputEventMouseMotion and _glisse:
		var d: Vector2 = e.relative / _zone().size * _vue.size
		_vue_cible.position -= d
		_vue.position -= d
		_libre = true
		return true
	return false

# Le bouton du bandeau et le conseil de combat suivent l'état de la bataille.
func _boutons() -> void:
	var peut := joueur_camp >= 0 and _suivie and _issue.is_empty()
	bouton_commandement.visible = peut
	if peut:
		var c := commande_en_cours()
		bouton_commandement.text = TB.lancer if en_placement() else (TB.confier if c else TB.prendre)
		bouton_commandement.tooltip_text = TB.lancer_aide if en_placement() else (TB.confier_aide if c else TB.prendre_aide)
	if peut and not _conseils.has(cle) and conseil == null:
		_conseils[cle] = true
		_ouvrir_conseil()
	if conseil != null and (not peut or commande_en_cours()):
		_fermer_conseil()
	selection = selection.filter(func(r): return regs.any(func(f): return f.reg == r and f.actifs > 0))

func _ouvrir_conseil() -> void:
	_pause_conseil = not pilote.horloge.en_pause
	if _pause_conseil:
		pilote.basculer_pause()
	conseil = Panel.new()
	conseil.add_theme_stylebox_override("panel", Interface._style(CUIR, OR, 2, 2, 2, 2))
	conseil.size = Vector2(640, 250)
	conseil.position = _zone().get_center() - conseil.size / 2.0 - Vector2(0, BANDEAU)
	add_child(conseil)
	var e0 := LectureBataille.bilan(_inst, joueur_camp)
	var e1 := LectureBataille.bilan(_inst, 1 - joueur_camp)
	var lignes := [[TB.conseil, 15, OR], [TB.conseil_texte % [nom_du_camp(joueur_camp), nom_du_camp(1 - joueur_camp), _lieu], 20, PAPIER],
		[TB.conseil_forces % [Interface.nombre(e0.engages), Interface.nombre(e1.engages)], 18, PAPIER], [TB.conseil_prendre, 14, PAPIER]]
	for i in lignes.size():
		var l := Label.new()
		l.text = lignes[i][0]
		l.position = Vector2(0, 18 + i * 36)
		l.size = Vector2(conseil.size.x, 30)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", lignes[i][1])
		l.add_theme_color_override("font_color", lignes[i][2])
		conseil.add_child(l)
	for i in 2:
		var b := bouton_commandement.duplicate()
		b.visible = true
		b.text = TB.prendre if i == 0 else TB.laisser
		b.size = Vector2(260, 44)
		b.position = Vector2(50 + i * 280, 180)
		b.pressed.connect(_choix_conseil.bind(i == 0))
		conseil.add_child(b)

func _choix_conseil(prendre: bool) -> void:
	if prendre:
		cmd.envoyer("commandement", {"mode": "joueur"})
		cmd.tous()
	_fermer_conseil()

func _fermer_conseil() -> void:
	if conseil != null:
		conseil.queue_free()
		conseil = null
	if _pause_conseil and pilote.horloge.en_pause:
		pilote.basculer_pause()
	_pause_conseil = false

# ---- Ce que lit le volet ----

func inst() -> Dictionary:
	return _inst

func vue() -> Rect2:
	return _vue

func couleurs(camp: int) -> Array:
	return _couleurs[camp]

func nom_du_camp(camp: int) -> String:
	return Lecture.nom_du_camp(_monde(), _camps[camp])

# Le régiment dont un carré est sous la souris (à moins d'un carré et demi).
func _survol() -> void:
	survol_reg = -1
	var p := get_local_mouse_position()
	if _inst.is_empty() or not _zone().has_point(p):
		return
	var limite := maxf(13.0, SQ * _echelle() * 1.5)
	var a := clampf(_depuis / _intervalle, 0.0, 1.0)
	for u in _inst.b.carres:
		if u.mort or u.sorti:
			continue
		var d: float = _position(u, a)[0].distance_to(p)
		if d < limite:
			limite = d
			survol_reg = int(u.reg)

# ---- Dessin ----

func _zone() -> Rect2:
	return Rect2(0, BANDEAU, size.x - VOLET, size.y - BANDEAU)

func _ecran(p: Vector2) -> Vector2:
	var zone := _zone()
	return zone.position + (p - _vue.position) / _vue.size * zone.size

func _echelle() -> float:
	return _zone().size.x / _vue.size.x

func _position(u: Dictionary, a: float) -> Array:
	var id := int(u.id)
	var q: Array = _apres.get(id, [float(u.x), float(u.y), float(u.ang)])
	var p: Array = _avant.get(id, q)
	return [_ecran(Vector2(p[0], p[1]).lerp(Vector2(q[0], q[1]), a)), lerp_angle(float(p[2]), float(q[2]), a)]

func _draw() -> void:
	if _inst.is_empty():
		draw_rect(_zone(), Color("6f7d45"))
		return
	var k := _echelle()
	var b: Dictionary = _inst.b
	draw_set_transform(_ecran(Vector2.ZERO), 0.0, Vector2.ONE * k)
	Dessin.terrain(self, _sol, b.terrain, k)
	draw_set_transform(Vector2.ZERO)
	if en_placement():
		var z := Ordres.zone_de_placement(joueur_camp)
		var r := Rect2(_ecran(z.position), _ecran(z.end) - _ecran(z.position))
		draw_rect(r, Color("f9ebc922"))
		draw_rect(r, Color("faf2cbd0"), false, 2.0)
	var a := clampf(_depuis / _intervalle, 0.0, 1.0)
	var d := maxf(SQ * k * 0.96, 4.2)
	var enseignes := {}    # régiment -> [point le plus au nord, camp]
	for u in b.carres:
		if u.mort or u.sorti:
			continue
		var pa := _position(u, a)
		var reg := int(u.reg)
		Dessin.carre(self, pa[0], pa[1], d, str(Types.TYPES.get(str(u.type), {}).get("genre", "inf")), _couleurs[int(u.camp)][0],
			{"deroute": u.deroute, "melee": not u.contacts.is_empty(), "choisi": int(u.camp) == notre and reg in selection, "montre": reg == survol_reg})
		if not u.deroute and (not enseignes.has(reg) or pa[0].y < enseignes[reg][0].y):
			enseignes[reg] = [pa[0], int(u.camp)]
	if d >= 9.0:
		for e in enseignes.values():
			Dessin.enseigne(self, e[0] - Vector2(0, d * 0.45), d, _couleurs[e[1]][0], _couleurs[e[1]][1])
	for f in b.fumee:
		var vie := maxf(float(f.vie), 0.01)
		var op := clampf(float(f.a) * (1.0 - float(f.t) / vie), 0.0, 1.0) * 0.45
		if op > 0.01:
			draw_circle(_ecran(Vector2(float(f.x), float(f.y))), float(f.r) * k, Color(0.92, 0.92, 0.9, op))
	_etiquette(enseignes)
	_ordres_visibles(a)
	_echelle_dessin(k)
	if not _issue.is_empty():
		_rapport()

# Les ordres des régiments choisis : un trait vers chaque but, une flèche
# moyenne, le cercle du dernier clic ; le cadre de sélection ; l'avis du moment.
func _ordres_visibles(a: float) -> void:
	var debut := Vector2.ZERO
	var fin := Vector2.ZERO
	var n := 0
	for u in _inst.b.carres:
		if not int(u.reg) in selection or u.mort or u.ordre == null or int(u.camp) != notre:
			continue
		var o: Dictionary = u.ordre
		var but: Vector2
		if o.type == "marche":
			but = _ecran(Vector2(float(o.x), float(o.y)))
		elif int(o.cible) >= 0 and int(o.cible) < _inst.b.carres.size():
			var c: Dictionary = _inst.b.carres[int(o.cible)]
			but = _ecran(Vector2(float(c.x), float(c.y)))
		else:
			continue
		var p: Vector2 = _position(u, a)[0]
		draw_line(p, but, Color("ffe5a754"), 1.0, true)
		debut += p
		fin += but
		n += 1
	if n > 0:
		debut /= n
		fin /= n
		draw_dashed_line(debut, fin, Color("fff0cdcf"), 2.3, 9.0)
		if debut.distance_to(fin) > 18.0:
			var dir := (fin - debut).normalized()
			var q := fin - dir * 14.0
			draw_colored_polygon(PackedVector2Array([fin, q + dir.orthogonal() * 6.0, q - dir.orthogonal() * 6.0]), PAPIER)
	if cmd.marque_t < 0.9:
		draw_arc(_ecran(cmd.marque), 11.0 + 15.0 * cmd.marque_t, 0.0, TAU, 36, PAPIER, 2.2, true)
	if cmd.cadre:
		var r := Rect2(cmd.cadre_debut, get_local_mouse_position() - cmd.cadre_debut).abs()
		draw_rect(r, Color("d6f4f42d"))
		draw_rect(r, PAPIER, false, 1.5)
	var police := get_theme_default_font()
	var bas := Vector2(_zone().get_center().x, size.y - 16)
	if cmd.avis_t > 0.0:
		draw_string(police, bas - Vector2(400, 26), cmd.avis, HORIZONTAL_ALIGNMENT_CENTER, 800, 18, OR)
	if en_placement():
		draw_string(police, bas - Vector2(560, 0), TB.placement, HORIZONTAL_ALIGNMENT_CENTER, 1120, 15, OR)
	elif commande_en_cours():
		draw_string(police, bas - Vector2(560, 0), TB.aide, HORIZONTAL_ALIGNMENT_CENTER, 1120, 14, Color(PAPIER, 0.8))
	else:
		draw_string(police, bas - Vector2(560, 0), TB.vue, HORIZONTAL_ALIGNMENT_CENTER, 1120, 14, Color(PAPIER, 0.7))

# Nom et effectif du régiment survolé, au-dessus de son enseigne.
func _etiquette(enseignes: Dictionary) -> void:
	if not enseignes.has(survol_reg):
		return
	for f in _regs[enseignes[survol_reg][1]]:
		if f.reg == survol_reg:
			var s: String = TB.etiquette % [f.nom, Interface.nombre(f.hommes)]
			var police := get_theme_default_font()
			var l := police.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			var p: Vector2 = enseignes[survol_reg][0] - Vector2(l / 2.0, 46)
			draw_rect(Rect2(p - Vector2(8, 18), Vector2(l + 16, 25)), Color(CUIR, 0.88))
			draw_string(police, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPIER)

# Rapport de fin : l'issue, puis engagés, pertes et restants de chaque camp.
func _rapport() -> void:
	var police := get_theme_default_font()
	var zone := _zone()
	draw_rect(zone, Color(0.02, 0.08, 0.11, 0.6))
	var r := Rect2(zone.get_center() - Vector2(380, 190), Vector2(760, 360))
	draw_rect(r, CUIR)
	draw_rect(r, OR, false, 2.0)
	var v := int(_issue.vainqueur)
	var noms := [nom_du_camp(0), nom_du_camp(1)]
	var mot: String = T.bataille_nulle if v < 0 else T.bataille_gagne % noms[v]
	if v >= 0 and joueur_camp >= 0:
		mot = TB.victoire if v == joueur_camp else TB.defaite
	draw_string(police, r.position + Vector2(0, 34), TB.rapport, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, OR)
	draw_string(police, r.position + Vector2(0, 82), mot, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 38, PAPIER)
	draw_string(police, r.position + Vector2(0, 112), TB.rapport_duree % _duree(float(_issue.duree)), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, PAPIER)
	for i in 2:
		var o := r.position + Vector2(40 + i * 360, 150)
		var engages := float(_issue.engages[i])
		var pertes := minf(float(_issue.pertes[i]), engages)
		draw_rect(Rect2(o + Vector2(0, -14), Vector2(16, 16)), _couleurs[i][0])
		draw_string(police, o + Vector2(26, 0), noms[i], HORIZONTAL_ALIGNMENT_LEFT, 290, 20, OR)
		var lignes := [[TB.engages, engages], [TB.pertes, pertes], [TB.restants, engages - pertes]]
		for j in 3:
			draw_string(police, o + Vector2(0, 36 + j * 30), lignes[j][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, PAPIER)
			draw_string(police, o + Vector2(160, 36 + j * 30), Interface.nombre(lignes[j][1]), HORIZONTAL_ALIGNMENT_RIGHT, 150, 17, PAPIER)
		# Jauge : la part des hommes encore debout.
		var j0 := Rect2(o + Vector2(0, 112), Vector2(310, 10))
		draw_rect(j0, Color("0a171c"))
		draw_rect(Rect2(j0.position, Vector2(j0.size.x * (1.0 - pertes / maxf(engages, 1.0)), j0.size.y)), _couleurs[i][0].lightened(0.2))
	draw_string(police, r.position + Vector2(0, r.size.y - 24), TB.rapport_suite, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, PAPIER)

func _echelle_dessin(k: float) -> void:
	var o := Vector2(30, size.y - 30)
	draw_line(o, o + Vector2(100.0 * k, 0), PAPIER, 3.0)
	draw_string(get_theme_default_font(), o + Vector2(0, -8), T.bataille_echelle, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PAPIER)
	# Nord en haut, rappelé par une flèche.
	var n := Vector2(size.x - VOLET - 40, size.y - 30)
	draw_colored_polygon(PackedVector2Array([n + Vector2(0, -34), n + Vector2(-9, -12), n + Vector2(9, -12)]), PAPIER)
	draw_string(get_theme_default_font(), n + Vector2(-6, 6), T.bataille_nord, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPIER)
