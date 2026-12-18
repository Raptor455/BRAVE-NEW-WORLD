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
	_echelle_dessin(k)
	if not _issue.is_empty():
		_rapport()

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
