extends Control

# Volet droit de l'écran de bataille, repris de l'ancien (panneau, minicarte) :
# la liste des régiments du camp suivi, avec effectif et moral, en pages de huit,
# les formations et postures, la rangée des groupes 1 à 9 et la mini-carte du
# champ. Il lit l'écran (ecran) et ne garde que les zones cliquables.

const Dessin = preload("res://affichage/ecrans/bataille_dessin.gd")
const Drapeau = preload("res://affichage/drapeau.gd")
const Interface = preload("res://affichage/interface.gd")
const T = preload("res://affichage/ecrans/textes_bataille.gd").T
const R = preload("res://simulation/bataille_regles.gd")

const NUIT := Color("0f222a")
const CUIVRE := Color("c9a24a")
const IVOIRE := Color("f1e2c0")
const PALE := Color("8fa3a0")
const LIGNES := 8
const Commande = preload("res://affichage/ecrans/bataille_commande.gd")
const MINI_K := 0.086

var ecran: Control
var zones := {}        # clé -> Rect2 (régiments « g:<reg> », boutons)
var survol := ""
var page := 0
const HAUT_LIGNE := 30.0

func cadre_mini() -> Rect2:
	var t := Vector2(R.LARGEUR, R.HAUTEUR) * MINI_K
	return Rect2(Vector2((size.x - t.x) / 2.0, size.y - t.y - 14.0), t)

# Va à la page où se trouve le régiment reg.
func montrer(reg: int) -> void:
	for i in ecran.regs.size():
		if ecran.regs[i].reg == reg:
			page = i / LIGNES

func cle_sous(p: Vector2) -> String:
	for cle in zones:
		if zones[cle].has_point(p):
			return cle
	return ""

func _process(_dt: float) -> void:
	survol = cle_sous(get_local_mouse_position())
	queue_redraw()

func mot(p: Vector2, s: String, corps: int, couleur: Color, alignement := HORIZONTAL_ALIGNMENT_LEFT, largeur := -1.0) -> void:
	draw_string(get_theme_default_font(), p, s, alignement, largeur, corps, couleur)

# Le nom d'un régiment dans sa ligne : un surnom de légende trop long passe en
# plus petit, puis s'abrège.
func _nom_court(p: Vector2, s: String, largeur: float, couleur: Color) -> void:
	var police := get_theme_default_font()
	var corps := 15
	while corps > 11 and police.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x > largeur:
		corps -= 1
	while s.length() > 4 and police.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x > largeur:
		s = s.substr(0, s.length() - 2) + "…"
	mot(p, s, corps, couleur)

func _draw() -> void:
	zones.clear()
	draw_rect(Rect2(Vector2.ZERO, size), NUIT)
	draw_line(Vector2.ZERO, Vector2(0, size.y), CUIVRE, 1.0)
	if ecran == null or ecran.inst().is_empty():
		return
	var regs: Array = ecran.regs
	mot(Vector2(18, 30), T.regiments_de % ecran.nom_du_camp(ecran.notre), 15, CUIVRE)
	var hommes := 0.0
	var moral := 0.0
	var actifs := 0
	for f in regs:
		hommes += f.hommes
		if f.actifs > 0:
			moral += f.moral
			actifs += 1
	mot(Vector2(18, 56), T.ligne_total % [Interface.nombre(hommes), roundi(moral / maxi(1, actifs))], 16, IVOIRE)
	var c: Array = ecran.couleurs(ecran.notre)
	var dernier := maxi(0, (regs.size() - 1) / LIGNES)
	page = clampi(page, 0, dernier)
	for i in range(page * LIGNES, mini(regs.size(), (page + 1) * LIGNES)):
		var f: Dictionary = regs[i]
		var r := Rect2(16, 70 + (i - page * LIGNES) * HAUT_LIGNE, size.x - 32, HAUT_LIGNE - 3)
		var cle := "g:%d" % f.reg
		var choisi: bool = f.reg in ecran.selection
		draw_rect(r, Color("255aab") if choisi else (Color("1f4350") if survol == cle or ecran.survol_reg == f.reg else Color("142d35")))
		draw_rect(r, Dessin.OR if choisi else Color("3a5258"), false, 1.0)
		var tex: Texture2D = Drapeau.texture(ecran.tenues[f.reg]) if ecran.tenues.has(f.reg) else null
		if tex != null:
			# Le drapeau de l'atelier à la place du carré (ancien jeu, bataille.gd:1117).
			draw_texture_rect(tex, Rect2(r.position + Vector2(5, 7.5), Vector2(24, 12)), false, Color(1, 1, 1, 0.5 if f.actifs == 0 else 1.0))
		else:
			Dessin.carre(self, r.position + Vector2(17, 13.5), -PI / 2.0, 16.0, f.genre, c[0], {"deroute": f.actifs == 0})
		var teinte := PALE if f.actifs == 0 else IVOIRE
		_nom_court(r.position + Vector2(34, 19), f.nom, r.size.x - 34 - 128, Color("e8c46a") if f.has("leg") and f.actifs > 0 else teinte)
		mot(r.position + Vector2(r.size.x - 122, 19), Interface.nombre(f.hommes), 15, CUIVRE, HORIZONTAL_ALIGNMENT_RIGHT, 50)
		# Jauge de moral, ou la mention de la déroute.
		var j := Rect2(r.position + Vector2(r.size.x - 64, 9), Vector2(56, 9))
		if f.actifs == 0:
			mot(r.position + Vector2(r.size.x - 70, 19), T.en_deroute, 12, Color("ffc1ab"))
		else:
			draw_rect(j, Color("0a171c"))
			var m := clampf(f.moral / 100.0, 0.0, 1.0)
			draw_rect(Rect2(j.position, Vector2(j.size.x * m, j.size.y)), Color("c0553f").lerp(Color("7fb069"), m))
			draw_rect(j, Color("3a5258"), false, 1.0)
		zones[cle] = r
	# Pages de huit (‹ ›), et « Tous » quand on commande.
	var y := 70.0 + LIGNES * HAUT_LIGNE + 2.0
	if ecran.commande_en_cours():
		_bouton(Rect2(16, y, 90, 26), "tous", T.tous, false)
	if dernier > 0:
		if page > 0:
			_bouton(Rect2(size.x - 150, y, 34, 26), "avant", "‹", false)
		if page < dernier:
			_bouton(Rect2(size.x - 50, y, 34, 26), "apres", "›", false)
		mot(Vector2(size.x - 116, y + 19), T.page % [page + 1, dernier + 1], 14, PALE, HORIZONTAL_ALIGNMENT_CENTER, 66)
	if ecran.commande_en_cours():
		_ordres(y + 52)
		_groupes(cadre_mini().position.y - 46)
	_minicarte()

func _bouton(r: Rect2, cle: String, texte: String, allume: bool, gris := false) -> void:
	draw_rect(r, Color("0b1a20") if gris else (Dessin.OR if allume else (Color("1f4350") if survol == cle else Color("142d35"))))
	draw_rect(r, Color("3a5258") if not allume else IVOIRE, false, 1.0)
	mot(r.position + Vector2(0, r.size.y / 2.0 + 5), texte, 13, PALE if gris else (NUIT if allume else IVOIRE), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if not gris:
		zones[cle] = r

# Formations et postures : grisées sans sélection (les formations sous deux
# régiments), allumées quand toute la sélection les suit.
func _ordres(y0: float) -> void:
	mot(Vector2(18, y0 - 6), T.ordres, 14, CUIVRE)
	var n: int = ecran.selection.size()
	var forme: String = ecran.forme_choisie()
	var tenue: String = ecran.tenue_choisie()
	for i in Commande.BOUTONS.size():
		var o: Array = Commande.BOUTONS[i]
		var r := Rect2(16 + (i % 3) * 96, y0 + (i / 3) * 33, 92, 29)
		var gris: bool = n == 0 or (o[0] == "formation" and n < 2)
		_bouton(r, "o:%d" % i, o[2], not gris and (o[1] == forme if o[0] == "formation" else o[1] == tenue), gris)

# Rangée des groupes 1 à 9 : clic crée ou rappelle, clic droit ou Ctrl remplace, Maj ajoute.
func _groupes(y: float) -> void:
	mot(Vector2(18, y), T.groupes, 14, CUIVRE)
	mot(Vector2(120, y), T.groupes_aide, 13, PALE, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 138)
	for n in range(1, 10):
		var r := Rect2(16 + (n - 1) * 32, y + 8, 27, 26)
		var lie: bool = ecran.cmd.groupes.has(n)
		var choisi: bool = lie and ecran.selection.size() == ecran.cmd.groupes[n].size() and ecran.selection.all(func(x): return x in ecran.cmd.groupes[n])
		draw_rect(r, Dessin.OR if choisi else (Color("255aab") if lie else NUIT))
		draw_rect(r, IVOIRE if survol == "num:%d" % n else (Dessin.OR if lie else Color("3a5258")), false, 1.0)
		mot(r.position + Vector2(0, 19), str(n), 14, NUIT if choisi else (IVOIRE if lie else PALE), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		zones["num:%d" % n] = r

func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]):
		return
	var cle := cle_sous(e.position)
	if cle.begins_with("num:"):
		var n := cle.substr(4).to_int()
		ecran.cmd.groupe(n, e.ctrl_pressed or e.meta_pressed or e.button_index == MOUSE_BUTTON_RIGHT or not ecran.cmd.groupes.has(n), e.shift_pressed)
		accept_event()
		return
	if e.button_index != MOUSE_BUTTON_LEFT:
		return
	match cle:
		"tous": ecran.cmd.tous()
		"avant": page -= 1
		"apres": page += 1
	if cle.begins_with("g:"):
		# Choisir et recadrer sur le régiment, comme l'ancien écran.
		var reg := cle.substr(2).to_int()
		# Le spectateur choisit aussi : la vue peut alors suivre ce régiment (F).
		ecran.cmd.choisir([reg], e.shift_pressed)
		ecran.viser_regiment(reg)
	elif cle == "mini":
		ecran.suivre = false
		ecran.centrer((e.position - zones.mini.position) / MINI_K)
	elif cle.begins_with("o:"):
		ecran.cmd.bouton(cle.substr(2).to_int())
	accept_event()

func _minicarte() -> void:
	var m := cadre_mini()
	draw_rect(m, Color("6b7254"))
	var b: Dictionary = ecran.inst().b
	for f in b.terrain.forets:
		draw_circle(m.position + Vector2(float(f.x), float(f.y)) * MINI_K, float(f.r) * MINI_K, Color("35552f"))
	for q in b.terrain.collines:
		draw_circle(m.position + Vector2(float(q.x), float(q.y)) * MINI_K, float(q.r) * MINI_K, Color(0.98, 0.93, 0.7, 0.28))
	var riv: Dictionary = b.terrain.get("riviere", {})
	if not riv.is_empty():
		var pts := PackedVector2Array()
		for q in riv.pts:
			pts.append(m.position + Vector2(float(q[0]), float(q[1])) * MINI_K)
		var cadre := PackedVector2Array([m.position, Vector2(m.end.x, m.position.y), m.end, Vector2(m.position.x, m.end.y)])
		for morceau in Geometry2D.intersect_polyline_with_polygon(pts, cadre):
			draw_polyline(morceau, Color("3f6f86"), maxf(1.5, float(riv.hw) * 2.0 * MINI_K))
	if b.terrain.has("murs"):
		var mp := PackedVector2Array()
		for q in b.terrain.murs.pts:
			mp.append(m.position + Vector2(float(q[0]), float(q[1])) * MINI_K)
		draw_colored_polygon(mp, Color("b3a07e"))
		mp.append(mp[0])
		draw_polyline(mp, Color("4a4238"), 1.5)
	for u in b.carres:
		if u.mort or u.sorti or ecran._cache(b, u):
			continue
		var p := m.position + Vector2(float(u.x), float(u.y)) * MINI_K
		if m.has_point(p):
			draw_circle(p, 1.8, Dessin.OR if int(u.reg) in ecran.selection else ecran.couleurs(int(u.camp))[0].lightened(0.15))
	var vue: Rect2 = ecran.vue()
	draw_rect(Rect2(m.position + vue.position * MINI_K, vue.size * MINI_K).intersection(m), IVOIRE, false, 1.1)
	draw_rect(m, CUIVRE, false, 1.0)
	zones["mini"] = m
