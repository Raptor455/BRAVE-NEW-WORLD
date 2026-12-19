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
const Conseil = preload("res://affichage/ecrans/bataille_conseil.gd")
const Champ = preload("res://simulation/bataille_champ.gd")
const Murs = preload("res://simulation/bataille_murs.gd")
const Legendes = preload("res://simulation/legendes.gd")
const Carte = preload("res://simulation/carte.gd")

var _voile: ImageTexture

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
var tenues := {}       # premier carré d'un régiment de l'atelier -> sa tenue (drapeau)
var _sol: Texture2D
var panneau: Panneau
var cmd: Commande
var bouton_commandement: Button
var conseil: Control        # conseil de combat, montré à l'ouverture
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
	if float(b.temps) != _t_lu:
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
		tenues = LectureBataille.tenues(m, _inst)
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
	if b.terrain.has("murs"):
		# l'assaut : la ville entière reste dans le cadre, centre compris
		var m: Dictionary = b.terrain.murs
		r = r.expand(Vector2(float(m.cx), float(m.cy) - (Murs.FACE - float(m.cy)) * 0.9))
	r = r.grow(160.0)
	var zone := _zone()
	var rapport := zone.size.x / zone.size.y
	var w := maxf(maxf(r.size.x, r.size.y * rapport), LARGEUR_MIN)
	var h := w / rapport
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

# La première armée du camp que le joueur commande (une voisine alliée peut précéder).
func armee_du_joueur() -> String:
	if joueur_camp < 0:
		return ""
	for aid in _inst.ids[joueur_camp]:
		if LectureBataille.Troupes.commande_par(_monde(), pilote.joueur, str(LectureBataille.Troupes.armee(_monde(), str(aid)).get("camp", ""))):
			return str(aid)
	return str(_inst.ids[joueur_camp][0])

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
	if _zone().has_point(get_local_mouse_position()) or e is InputEventMouseButton and not e.pressed:
		if cmd.souris(e):
			accept_event()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and not _issue.is_empty() \
			and e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_fermer()
		return
	if e is InputEventKey and e.pressed and not e.echo and cmd.touche(e):
		get_viewport().set_input_as_handled()

# Le bouton du bandeau et le conseil de combat suivent l'état de la bataille.
func _boutons() -> void:
	var peut := joueur_camp >= 0 and _suivie and _issue.is_empty()
	bouton_commandement.visible = peut
	if peut:
		var c := commande_en_cours()
		bouton_commandement.text = TB.confier if c else TB.prendre
		bouton_commandement.tooltip_text = TB.confier_aide if c else TB.prendre_aide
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
	conseil = Conseil.new(self, joueur_camp)
	add_child(conseil)
	conseil.position = _zone().get_center() - conseil.size / 2.0
	conseil.choix.connect(_choix_conseil)

# « livrer » : le joueur commande ; « laisser » : l'IA mène sous ses yeux ;
# « auto » et « retraite » tranchent la bataille aussitôt (commande trancher_bataille).
func _choix_conseil(quoi: String) -> void:
	if quoi == "registre":
		# le registre s'ouvre par-dessus ; le conseil reste ouvert dessous
		var r = load("res://affichage/ecrans/batailles.tscn").instantiate()
		r.pilote = pilote
		add_child(r)
		return
	match quoi:
		"livrer":
			cmd.envoyer("commandement", {"mode": "joueur"})
			cmd.tous()
		"auto", "retraite":
			var r: String = pilote.essayer("trancher_bataille", {"armee": armee_du_joueur(), "issue": quoi})
			if r != "":
				cmd.dire(r)
				return    # refusé : le conseil reste ouvert pour un autre choix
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
	var a := clampf(_depuis / _intervalle, 0.0, 1.0)
	var d := maxf(SQ * k * 0.96, 4.2)
	var enseignes := {}    # régiment -> [point le plus au nord, camp]
	for u in b.carres:
		if u.mort or u.sorti or _cache(b, u):
			continue
		var pa := _position(u, a)
		var reg := int(u.reg)
		Dessin.carre(self, pa[0], pa[1], d, str(Types.TYPES.get(str(u.type), {}).get("genre", "inf")), _couleurs[int(u.camp)][0],
			{"deroute": u.deroute, "melee": not u.contacts.is_empty(), "choisi": int(u.camp) == notre and reg in selection, "montre": reg == survol_reg})
		if not u.deroute and (not enseignes.has(reg) or pa[0].y < enseignes[reg][0].y):
			enseignes[reg] = [pa[0], int(u.camp), u.get("leg", {})]
	if d >= 9.0:
		for reg in enseignes:
			var e: Array = enseignes[reg]
			if not e[2].is_empty():
				# l'étendard d'un régiment légendaire : ses couleurs et son surnom (bloc 019)
				var cl: Array = Legendes.COULEURS[int(e[2].c) % Legendes.COULEURS.size()]
				Dessin.enseigne(self, e[0] - Vector2(0, d * 0.45), d * 1.5, Color(cl[0]), Color(cl[1]), tenues.get(reg, {}))
				var police := get_theme_default_font()
				var nom := str(e[2].n)
				var l := police.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				var pn: Vector2 = e[0] - Vector2(l / 2.0, d * 0.45 + clampf(d * 1.65, 14.0, 50.0) + 4.0)
				draw_rect(Rect2(pn - Vector2(4, 12), Vector2(l + 8, 16)), Color(CUIR, 0.7))
				draw_string(police, pn, nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("e8c46a"))
			else:
				Dessin.enseigne(self, e[0] - Vector2(0, d * 0.45), d, _couleurs[e[1]][0], _couleurs[e[1]][1], tenues.get(reg, {}))
	for f in b.fumee:
		var vie := maxf(float(f.vie), 0.01)
		var op := clampf(float(f.a) * (1.0 - float(f.t) / vie), 0.0, 1.0) * 0.45
		if op > 0.01:
			draw_circle(_ecran(Vector2(float(f.x), float(f.y))), float(f.r) * k, Color(0.92, 0.92, 0.9, op))
	_chefs(b, a, d)
	if b.get("brume", false):
		_brume(b, a)
	_annonce(b)
	_place(b)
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
	if commande_en_cours():
		draw_string(police, bas - Vector2(560, 0), TB.aide, HORIZONTAL_ALIGNMENT_CENTER, 1120, 14, Color(PAPIER, 0.8))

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
	var r := Rect2(zone.get_center() - Vector2(380, 220), Vector2(760, 430))
	draw_rect(r, CUIR)
	draw_rect(r, OR, false, 2.0)
	var v := int(_issue.vainqueur)
	var noms := [nom_du_camp(0), nom_du_camp(1)]
	var mot: String = T.bataille_nulle if v < 0 else T.bataille_gagne % noms[v]
	if v >= 0 and joueur_camp >= 0:
		mot = TB.victoire if v == joueur_camp else TB.defaite
	draw_string(police, r.position + Vector2(0, 34), TB.rapport, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, OR)
	draw_string(police, r.position + Vector2(0, 82), mot, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 38, PAPIER)
	var sous: String = TB.rapport_duree % _duree(float(_issue.duree))
	if str(_issue.get("issue", "")) == "auto":
		sous = TB.auto
	elif str(_issue.get("issue", "")) == "retraite" and v >= 0:
		sous = TB.suite_retraite
		mot = TB.retraite_de % noms[1 - v]
	draw_string(police, r.position + Vector2(0, 112), sous, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, PAPIER)
	for i in 2:
		var o := r.position + Vector2(40 + i * 360, 150)
		var engages := float(_issue.engages[i])
		var pertes := minf(float(_issue.pertes[i]), engages)
		draw_rect(Rect2(o + Vector2(0, -14), Vector2(16, 16)), _couleurs[i][0])
		draw_string(police, o + Vector2(26, 0), noms[i], HORIZONTAL_ALIGNMENT_LEFT, 290, 20, OR)
		var lignes := [[TB.engages, Interface.nombre(engages)], [TB.pertes, Interface.nombre(pertes)],
			[TB.restants, Interface.nombre(engages - pertes)]]
		# Retour en campagne : ce que l'armée garde après le repli et les régiments dissous (registre V250).
		if _issue.has("retour"):
			var ret := float(_issue.retour[i])
			lignes.append([TB.retour, TB.retour_part % [Interface.nombre(ret), roundi(100.0 * ret / maxf(engages, 1.0))]])
		for j in lignes.size():
			draw_string(police, o + Vector2(0, 36 + j * 30), lignes[j][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, PAPIER)
			draw_string(police, o + Vector2(160, 36 + j * 30), lignes[j][1], HORIZONTAL_ALIGNMENT_RIGHT, 150, 17, PAPIER)
		# Jauge : la part des hommes encore debout.
		var j0 := Rect2(o + Vector2(0, 142), Vector2(310, 10))
		draw_rect(j0, Color("0a171c"))
		draw_rect(Rect2(j0.position, Vector2(j0.size.x * (1.0 - pertes / maxf(engages, 1.0)), j0.size.y)), _couleurs[i][0].lightened(0.2))
	var suite := LectureBataille.consequences(_monde(), _issue)
	if suite != "":
		draw_multiline_string(police, r.position + Vector2(40, r.size.y - 76), suite, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 80, 15, 2, OR)
	draw_string(police, r.position + Vector2(0, r.size.y - 24), TB.rapport_suite, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, PAPIER)

# Un ennemi que nos régiments ne voient pas (bois, brume) n'est pas dessiné.
func _cache(b: Dictionary, u: Dictionary) -> bool:
	return joueur_camp >= 0 and int(u.camp) != joueur_camp and b.get("vue", false) and not bool(u.get("vu", true))

# Le général chevauche avec un régiment : une étoile et son nom au-dessus.
func _chefs(b: Dictionary, a: float, d: float) -> void:
	if d < 6.0:
		return
	var police := get_theme_default_font()
	for o in b.get("chefs", []):
		var u: Dictionary = b.carres[int(o.carre)]
		if o.tombe or u.mort or _cache(b, u):
			continue
		var p: Vector2 = _position(u, a)[0] - Vector2(0, d * 1.6 + 10)
		var s := "★ " + str(o.nom) if d >= 9.0 else "★"
		var l := police.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_rect(Rect2(p - Vector2(l / 2.0 + 4, 13), Vector2(l + 8, 17)), Color(CUIR, 0.75))
		draw_string(police, p - Vector2(l / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, OR if bool(o.chef) else PAPIER)

# Voile de brume : blanc laiteux, éclairci autour de nos régiments (280 m). Une petite
# image d'opacité, étirée en douceur sur le champ.
func _brume(b: Dictionary, a: float) -> void:
	var zone := _zone()
	var miens := []
	for u in b.carres:
		if not u.mort and not u.sorti and (joueur_camp < 0 or int(u.camp) == notre):
			miens.append(_position(u, a)[0])
	var r := Champ.VUE_BRUME * _echelle()
	var n := Vector2i(48, 30)
	var cel := zone.size / Vector2(n - Vector2i.ONE)
	var img := Image.create(n.x, n.y, false, Image.FORMAT_RGBA8)
	for j in n.y:
		for i in n.x:
			var c := zone.position + cel * Vector2(i, j)
			var dm := 1.0e12
			for p in miens:
				dm = minf(dm, c.distance_squared_to(p))
			var k := clampf((sqrt(dm) - r * 0.35) / (r * 0.75), 0.0, 1.0)
			img.set_pixel(i, j, Color(0.87, 0.88, 0.85, 0.74 * k))
	if _voile == null:
		_voile = ImageTexture.create_from_image(img)
	else:
		_voile.update(img)
	draw_texture_rect(_voile, zone, false)

# L'annonce du moment (renforts, chef tombé, embuscade) : cinq secondes de bataille.
func _annonce(b: Dictionary) -> void:
	var an: Array = b.get("annonces", [])
	if an.is_empty() or float(b.temps) - float(an.back().t) > 5.0:
		return
	var x: Dictionary = an.back()
	var notre_camp := int(x.camp) == notre
	var s := ""
	match str(x.k):
		"renforts": s = (TB.annonce_renforts if notre_camp else TB.annonce_renforts_ennemis) % str(x.quoi)
		"chef_tue": s = TB.annonce_chef_tue % str(x.quoi)
		"chef_fuit": s = TB.annonce_chef_fuit % str(x.quoi)
		"surprise": s = TB.annonce_surprise_nous if notre_camp else (TB.annonce_surprise_bois if str(x.quoi) == "bois" else TB.annonce_surprise_brume)
		"legende": s = (TB.annonce_legende_nous if notre_camp else TB.annonce_legende_eux) % str(x.quoi)
		"murs_porte": s = TB.annonce_porte_nous if notre_camp else TB.annonce_porte_ennemi
		"murs_acces": s = TB.annonce_acces
		"murs_rempart": s = TB.annonce_rempart_nous if notre_camp else TB.annonce_rempart_ennemi
		"murs_echelle": s = TB.annonce_echelle_ennemi if notre_camp else TB.annonce_echelle_nous
		"murs_prise": s = TB.annonce_prise % _nom_place()
	if s == "":
		return
	var police := get_theme_default_font()
	var l := police.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var p := Vector2(_zone().get_center().x - l / 2.0, _zone().position.y + 46)
	draw_rect(Rect2(p - Vector2(18, 26), Vector2(l + 36, 38)), Color(0.08, 0.07, 0.05, 0.9))
	draw_rect(Rect2(p - Vector2(18, 26), Vector2(l + 36, 38)), Color(OR, 0.5), false, 1.0)
	draw_string(police, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PAPIER if notre_camp else Color("f0b090"))

func _nom_place() -> String:
	return str(Carte.lieu(str(_inst.get("lieu", ""))).get("nom", ""))

# L'assaut d'une place : le centre tenu (60 s) et les portes, sous le bandeau.
func _place(b: Dictionary) -> void:
	if not b.terrain.has("murs") or not _issue.is_empty():
		return
	var m: Dictionary = b.terrain.murs
	var ouvertes := 0
	for g in m.portes:
		if g.genre == "breche" or bool(g.ouverte):
			ouvertes += 1
	var s := TB.place_etat % [_nom_place(), roundi(100.0 * float(m.cap) / Murs.CENTRE), ouvertes, m.portes.size()]
	var police := get_theme_default_font()
	var l := police.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var p := Vector2(_zone().get_center().x - l / 2.0, _zone().end.y - 24)
	draw_rect(Rect2(p - Vector2(12, 18), Vector2(l + 24, 26)), Color(0.08, 0.07, 0.05, 0.8))
	draw_string(police, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, PAPIER)

func _echelle_dessin(k: float) -> void:
	var o := Vector2(30, size.y - 30)
	draw_line(o, o + Vector2(100.0 * k, 0), PAPIER, 3.0)
	draw_string(get_theme_default_font(), o + Vector2(0, -8), T.bataille_echelle, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PAPIER)
	# Le champ est tourné vers l'ennemi (l'attaquant vient du bas) : la flèche montre le vrai nord.
	var av: Array = _inst.get("avant", [0.0, -1.0]) if not _inst.is_empty() else [0.0, -1.0]
	var dn := Vector2(-float(av[0]), float(av[1])).normalized()
	var n := Vector2(size.x - VOLET - 40, size.y - 52)
	var cote := dn.orthogonal()
	draw_colored_polygon(PackedVector2Array([n + dn * 20.0, n - dn * 4.0 + cote * 9.0, n - dn * 4.0 - cote * 9.0]), PAPIER)
	draw_string(get_theme_default_font(), n - dn * 22.0 + Vector2(-6, 6), T.bataille_nord, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPIER)
