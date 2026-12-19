extends Node2D

# Mode de carte « Provinces » (Z) et « Fronts », repris de pilote180.gd et fronts220.gd :
# bassins des provinces colorés par région (France) ou par pays, provinces disputées
# hachurées de rouge, noms des régions au loin, des provinces dès ×1,4 (avec « ! » si
# disputée, un clic ouvre la fiche du chef-lieu). Fronts : alertes du pays joué, la carte
# va sur la première place menacée. Pays (europe240.gd) : atlas d'Europe, un pays choisi
# centre la carte et liste ses provinces, puis le registre des lieux d'une province. Lit le domaine controle (simulation/controle.gd)
# par lecture_provinces.gd ; rien ici n'écrit l'état.

const LP = preload("res://affichage/lecture_provinces.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Temps = preload("res://simulation/temps.gd")
const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_outils.gd").T

const PAS := 5.0             # km de carte par pixel du fond
const RAYON := 14            # pixels : un lieu colore jusqu'à 70 km autour de lui
const ZOOM_PROVINCES := 1.4
const ZOOM_NOMS := 3.6
const VISIBLE := Rect2(-100, 70, 1800, 830)
const PANNEAU := Rect2(18, 140, 372, 0)
const LIGNE := 30.0
const ALERTES_MAX := 10

var terrain
var pilote
var scene
var actif := false
var vue := "provinces"         # provinces, fronts ou pays
var fronts := false              # vue == "fronts" (lu par l'écran Vues)
var code := ""                   # pays de l'atlas ("" : toute l'Europe)
var province := ""               # province du registre
var page := 0                    # page de la liste des provinces d'un pays
const PAR_PAGE := 10
var _cache := []                 # [clé, données] du panneau de l'atlas
var alertes: Array = []
var _fond: ImageTexture
var _image: Image                   # fond prêt, construit dans un fil à part
var _tache := -1
var _avec_terre := false            # fond fait avec le masque terre/mer
var _coin := Vector2.ZERO           # coin haut-gauche du fond, en km de carte
var _pixels := {}                   # province -> PackedInt32Array des pixels (x + y * largeur)
var _taille := Vector2i.ZERO
var _masque: ImageTexture
var _disputees: Array = []
var _touches: Array = []            # [Rect2, lieu]
var _vue := []
var _revision := 0

# L'atlas se dessine sur un nœud fils placé au-dessus des calques suivants (routes, villes) :
# rien de la carte ne passe sur le panneau.
var _haut := Node2D.new()
var _toile: CanvasItem = self
var _touches_atlas := []

func _ready() -> void:
	add_to_group("provinces_carte")
	_haut.z_index = 100
	_haut.draw.connect(_dessiner_atlas)
	add_child(_haut)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func _monde():
	return pilote.partie.monde if pilote != null and pilote.partie != null else null

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_Z and not e.ctrl_pressed:
		# pas sous un écran ouvert (Diplomatie, Gouvernement…), comme 70_etapes.gd
		if scene == null or is_instance_valid(scene.get("ecran")):
			return
		var texte := action("provinces")
		if texte != "" and scene.get("interface") != null:
			scene.interface.annoncer(texte)
		get_viewport().set_input_as_handled()

# Porte des écrans (Vues) et des touches : rend le texte à annoncer.
func action(cle: String) -> String:
	match cle:
		"provinces":
			actif = not (actif and vue == "provinces")
			_vue_choisie("provinces")
			# Comme pilote180.gd : la carte recule sur le royaume du pays joué (×0,66).
			if actif and terrain != null:
				terrain.situer(_centre_du_pays(camp()), 0.66)
			queue_redraw()
			return T.provinces_oui if actif else T.provinces_non
		"pays":
			if actif and vue == "pays":
				actif = false
				queue_redraw()
				return T.provinces_non
			actif = true
			_vue_choisie("pays")
			choisir("")
			return T.vue_pays
		"fronts":
			if actif and vue == "fronts":
				actif = false
				queue_redraw()
				return T.provinces_non
			actif = true
			_vue_choisie("fronts")
			alertes = LP.alertes(_monde(), camp())
			if not alertes.is_empty() and terrain != null:
				terrain.situer(Lecture.lieu(alertes[0].lieu).get("p", terrain.centre), 6.0)
			queue_redraw()
			return T.fronts_aucun if alertes.is_empty() else T.fronts_n % alertes.size()
	return ""

func _vue_choisie(v: String) -> void:
	vue = v
	fronts = v == "fronts"
	code = ""
	province = ""

# Atlas : un pays (ou toute l'Europe si "") ; la carte se cadre dessus (europe240.gd).
func choisir(c: String, prov := "") -> void:
	if c != code:
		page = 0
	code = c
	province = prov
	queue_redraw()
	if terrain == null:
		return
	if c == "":
		terrain.situer(Vector2(180, -60), 0.38)
		return
	var zone := Rect2()
	var premier := true
	for nom in (LP.provinces_du_pays(c) if prov == "" else [prov]):
		for s in LP.provinces()[nom].sites:
			zone = Rect2(s[1], Vector2.ZERO) if premier else zone.expand(s[1])
			premier = false
	if prov == "":
		var z := clampf(minf(895.0 / (zone.size.x + 60.0), 512.0 / (zone.size.y + 55.0)), 0.55, 5.0)
		terrain.situer(zone.get_center() - Vector2(8.0, 35.0) / z, z)
	else:
		var z := clampf(minf(925.0 / (zone.size.x + 18.0), 530.0 / (zone.size.y + 18.0)), 0.55, 8.0)
		terrain.situer(zone.get_center() - Vector2(160.0, 8.0) / z, z)

func _centre_du_pays(pays: String) -> Vector2:
	var c := Vector2.ZERO
	var n := 0
	var infos := LP.provinces()
	for nom in infos:
		if infos[nom].souverain == pays:
			c += infos[nom].centre
			n += 1
	return c / n if n > 0 else Vector2(-90, 235)

# Pays joué : la couronne, ou celle qui emploie la compagnie.
func camp() -> String:
	var monde = _monde()
	if monde == null:
		return ""
	if pilote.mode == "couronne":
		return Lecture.camp_du_joueur(monde, pilote.joueur, "couronne")
	var o := get_tree().get_first_node_in_group("outils_carte") if is_inside_tree() else null
	if o != null and o.has_method("capitale"):
		var cap: String = o.capitale()
		return String(monde.DOMAINES["sieges"].maitre(monde, cap)) if cap != "" else ""
	return ""

func _process(_dt: float) -> void:
	if terrain == null or not actif:
		return
	# Le fond se construit dans un fil à part (environ une seconde) : la carte ne gèle pas.
	if _tache >= 0 and WorkerThreadPool.is_task_completed(_tache):
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_fond = ImageTexture.create_from_image(_image)
		_masque = null
		queue_redraw()
	if _tache < 0 and (_fond == null or (not _avec_terre and _grille() != null)):
		_lancer()
	var r := LP.revision(_monde())
	var etat := [terrain.centre, terrain.zoom, vue, code, province]
	if etat != _vue or r != _revision:
		if r != _revision:
			_revision = r
			_disputees = LP.disputees(_monde())
			_masque = null
			if fronts:
				alertes = LP.alertes(_monde(), camp())
		_vue = etat
		queue_redraw()

# ---- Fond des provinces (une fois) ----

func _grille() -> Image:
	var geo = terrain.geo if terrain != null else null
	return geo.provinces if geo != null and geo.get("provinces") != null else null

func _lancer() -> void:
	LP.provinces()   # catalogue lu ici, pas dans le fil
	var grille := _grille()
	_avec_terre = grille != null
	_tache = WorkerThreadPool.add_task(_construire.bind(grille, terrain.geo if grille != null else null))

func _construire(grille: Image, geo) -> void:
	var infos := LP.provinces()
	var boite := Rect2()
	var premier := true
	for nom in infos:
		for s in infos[nom].sites:
			boite = Rect2(s[1], Vector2.ZERO) if premier else boite.expand(s[1])
			premier = false
	boite = boite.grow(RAYON * PAS)
	_coin = boite.position
	_taille = Vector2i((boite.size / PAS).ceil())
	var n := _taille.x * _taille.y
	var distances := PackedFloat32Array()
	distances.resize(n)
	distances.fill(1.0e8)
	var indices := PackedInt32Array()
	indices.resize(n)
	indices.fill(-1)
	var noms := infos.keys()
	var r2 := float(RAYON * RAYON)
	for i in noms.size():
		for s in infos[noms[i]].sites:
			var pos: Vector2 = (s[1] - _coin) / PAS
			for y in range(maxi(0, int(pos.y) - RAYON), mini(_taille.y, int(pos.y) + RAYON + 1)):
				var dy := y + 0.5 - pos.y
				var dx_max := sqrt(maxf(0.0, r2 - dy * dy))
				for x in range(maxi(0, floori(pos.x - dx_max)), mini(_taille.x, ceili(pos.x + dx_max))):
					var dx := x + 0.5 - pos.x
					var d := dx * dx + dy * dy
					var k := x + y * _taille.x
					if d < r2 and d < distances[k]:
						distances[k] = d
						indices[k] = i
	var image := Image.create(_taille.x, _taille.y, false, Image.FORMAT_RGBA8)
	var listes := {}
	for nom in noms:
		listes[nom] = PackedInt32Array()
	for y in range(1, _taille.y):
		for x in range(1, _taille.x):
			var k := x + y * _taille.x
			var i := indices[k]
			if i < 0:
				continue
			if grille != null:
				# seulement la terre (grille des parcelles de geographie.gd, 3 km par pixel)
				var km: Vector2 = geo.km(_coin + Vector2(x + 0.5, y + 0.5) * PAS)
				if km.x < 0 or km.y < 0 or km.x >= grille.get_width() * 3 or km.y >= grille.get_height() * 3:
					continue
				if grille.get_pixel(int(km.x / 3.0), int(km.y / 3.0)).b <= 0.5:
					continue
			var bord := i != indices[k - 1] or i != indices[k - _taille.x]
			var c: Color = infos[noms[i]].teinte
			image.set_pixel(x, y, Color("392f38aa") if bord else Color(c, 0.45))
			listes[noms[i]].append(k)
	_pixels = listes
	_image = image

# Hachures rouges sur les provinces disputées, refaites quand la liste change.
func _hachures() -> void:
	var im := Image.create(_taille.x, _taille.y, false, Image.FORMAT_RGBA8)
	for nom in _disputees:
		for k in _pixels.get(nom, PackedInt32Array()):
			var x: int = k % _taille.x
			var y: int = k / _taille.x
			im.set_pixel(x, y, Color("983627bc") if (x + y) % 5 < 2 else Color("be482e56"))
	_masque = ImageTexture.create_from_image(im)

# ---- Dessin ----

func _draw() -> void:
	_touches.clear()
	if terrain == null or not actif:
		return
	if _fond == null:
		return
	var z: float = terrain.zoom
	var cadre := Rect2(terrain.ecran(_coin), Vector2(_taille) * PAS * z)
	# de près, le fond (5 km par pixel) s'efface pour laisser voir la carte locale
	var voile := Color(1, 1, 1, clampf(remap(z, ZOOM_NOMS, 6.0, 1.0, 0.2), 0.2, 1.0))
	draw_texture_rect(_fond, cadre, false, voile)
	if not _disputees.is_empty():
		if _masque == null:
			_hachures()
		draw_texture_rect(_masque, cadre, false, voile)
	if vue == "pays" and code == "":
		_reperes_des_pays()
	elif vue == "pays" and province == "" and z < ZOOM_NOMS:
		_noms_des_provinces(code)
	elif z < ZOOM_PROVINCES:
		_noms_des_regions()
	elif z < ZOOM_NOMS:
		_noms_des_provinces()
	if vue == "fronts":
		_panneau()
	_haut.queue_redraw()

func _dessiner_atlas() -> void:
	_touches_atlas.clear()
	if terrain == null or not actif or _fond == null or vue != "pays":
		return
	var t := _touches
	_touches = _touches_atlas
	_toile = _haut
	_atlas()
	_toile = self
	_touches = t

func _etiquette(r: Rect2, texte: String, taille: int, fond: Color, bord: Color, couleur: Color) -> void:
	draw_style_box(H.boite(fond, bord, 3), r)
	draw_string(H.police("gras"), Vector2(r.position.x, r.get_center().y + taille * 0.36), texte,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, taille, couleur)

func _libre(r: Rect2, pris: Array) -> bool:
	if not VISIBLE.encloses(r):
		return false
	for q in pris:
		if q.intersects(r):
			return false
	return true

func _noms_des_regions() -> void:
	var pris := []
	var f := H.police("gras")
	var infos := LP.provinces()
	for k in LP.regions():
		# hors de France, la région est le pays : son nom est déjà gravé par 30_pays.gd
		if _est_un_pays(k):
			continue
		var g: Dictionary = LP.regions()[k]
		var nom := String(g.nom).to_upper()
		var w := f.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16
		var p: Vector2 = terrain.ecran(g.centre)
		var teinte := Color.WHITE
		for prov in infos:
			if infos[prov].region == k:
				teinte = infos[prov].teinte.lightened(0.2)
				break
		for dy in [0, -23, 23, -46, 46]:
			var r := Rect2(p + Vector2(-w / 2.0, dy - 11), Vector2(w, 22))
			if _libre(r, pris):
				_etiquette(r, nom, 13, Color("122734ec"), teinte, teinte)
				pris.append(r)
				break

static func _est_un_pays(region: String) -> bool:
	return region.length() == 3 and region == region.to_lower() and LP.Donnees.lire("localites").get("pays", {}).has(region)

func _noms_des_provinces(seul := "") -> void:
	var pris := [_cadre_atlas()] if vue == "pays" else []
	var f := H.police("gras")
	var infos := LP.provinces()
	var ordre: Array = infos.keys() if seul == "" else LP.provinces_du_pays(seul).duplicate()
	# les provinces disputées d'abord : leur nom passe avant les autres
	ordre.sort_custom(func(a, b): return a in _disputees and not b in _disputees)
	for nom in ordre:
		var p: Vector2 = terrain.ecran(infos[nom].centre)
		if not VISIBLE.has_point(p):
			continue
		var conteste: bool = nom in _disputees
		var texte := String(nom).to_upper() + ("  !" if conteste else "")
		var w := f.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 12
		var r := Rect2(p - Vector2(w * 0.5, 11), Vector2(w, 22))
		if not _libre(r, pris):
			continue
		if conteste:
			_etiquette(r, texte, 14, Color("803529"), H.OR, Color("ffefc7"))
		else:
			draw_string_outline(f, Vector2(r.position.x, p.y + 5), texte, HORIZONTAL_ALIGNMENT_CENTER, w, 14, 4, Color("1d1712c8"))
			draw_string(f, Vector2(r.position.x, p.y + 5), texte, HORIZONTAL_ALIGNMENT_CENTER, w, 14, Color("ffefc7"))
		pris.append(r)
		_touches.append([r, ("voir:" + nom) if seul != "" else "lieu:" + infos[nom].chef])

# Panneau des fronts : une ligne par lieu menacé, un clic y mène.
func _panneau() -> void:
	var n := mini(alertes.size(), ALERTES_MAX)
	var cadre := Rect2(PANNEAU.position, Vector2(PANNEAU.size.x, 58 + maxi(1, n) * LIGNE))
	H.ecrin(self, cadre)
	var f := H.police("gras")
	draw_string(H.police("titre"), cadre.position + Vector2(16, 32), T.fronts_titre % Lecture.nom_du_camp(_monde(), camp()) if camp() != "" else T.fronts,
		HORIZONTAL_ALIGNMENT_LEFT, cadre.size.x - 32, 19, H.IVOIRE)
	if n == 0:
		draw_string(f, cadre.position + Vector2(16, 72), T.fronts_aucun, HORIZONTAL_ALIGNMENT_LEFT, cadre.size.x - 32, 14, H.IVOIRE)
		return
	for i in n:
		var a: Dictionary = alertes[i]
		var r := Rect2(cadre.position + Vector2(10, 48 + i * LIGNE), Vector2(cadre.size.x - 20, LIGNE - 4))
		draw_rect(r, Color("803529b0") if a.gravite == 3 else Color("3a2c25b0"))
		draw_string(f, r.position + Vector2(8, 19), "%s · %s" % [a.nom, a.texte], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 16, 14, H.IVOIRE)
		_touches.append([r, "aller:" + String(a.lieu)])

# ---- Atlas d'Europe (vue Pays) ----

func _cadre_atlas() -> Rect2:
	return Rect2(PANNEAU.position, Vector2(PANNEAU.size.x, 470))

# Données du panneau, refaites seulement quand l'état ou le choix change.
func _donnees_atlas() -> Dictionary:
	# l'appui des armées change sans changer la révision : on refait aussi chaque jour
	var monde = _monde()
	var cle := [_revision, code, province, int(monde.etat["temps"].jour) if monde != null else 0]
	if not _cache.is_empty() and _cache[0] == cle:
		return _cache[1]
	var d := {}
	if province != "":
		d = LP.registre(monde, province)
	elif code != "":
		d = LP.bilan_pays(monde, code)
		d["liste"] = LP.liste_du_pays(monde, code)
	else:
		d["liste"] = []
		for c in LP.pays():
			d.liste.append({"code": c, "provinces": LP.provinces_du_pays(c).size(), "disputee": LP.bilan_pays(monde, c).disputee})
	_cache = [cle, d]
	return d

func _texte(p: Vector2, t: String, taille: int, couleur: Color, police := "gras", largeur := -1.0) -> void:
	_toile.draw_string(H.police(police), p, t, HORIZONTAL_ALIGNMENT_LEFT, largeur, taille, couleur)

func _case(r: Rect2, cle: String, bord: Color) -> void:
	_toile.draw_style_box(H.boite(Color("102834"), bord, 4), r)
	_touches.append([r, cle])

func _atlas() -> void:
	var cadre := _cadre_atlas()
	H.ecrin(_toile, cadre)
	var o := cadre.position + Vector2(22, 0)
	var d := _donnees_atlas()
	_bouton(Rect2(cadre.end.x - 40, cadre.position.y + 12, 28, 28), "✕", "fermer")
	var vert := Color("92d7c5")
	var rouge := Color("ffab83")
	if province != "":
		_texte(o + Vector2(0, 36), T.province_de % LP.Controle.nom_pays(code).to_upper(), 13, H.OR)
		_texte(o + Vector2(0, 70), province, 20, H.IVOIRE, "titre", 220)
		_bouton(Rect2(cadre.position + Vector2(cadre.size.x - 132, 46), Vector2(112, 30)), T.retour_pays, "pays:" + code)
		# Phase de la province (FRONTS220.md : sûre, contestée, occupée, conquise) et l'or perdu par mois.
		var ligne: String = T.phase_controle % [T.phases.get(d.get("phase", "sure"), ""), d.get("part", 100), d.get("isoles", 0), d.get("sieges", 0)]
		if int(d.get("perte", 0)) > 0:
			ligne += T.phase_perte % int(d.perte)
		_texte(o + Vector2(0, 96), ligne, 14, rouge if d.get("disputee", false) else vert, "gras", cadre.size.x - 44)
		for i in d.get("lieux", []).size():
			var l: Dictionary = d.lieux[i]
			var r := Rect2(o + Vector2(0, 108 + 32 * i), Vector2(cadre.size.x - 44, 29))
			_case(r, "aller:" + String(l.id), rouge if l.danger else H.TRAIT)
			_texte(r.position + Vector2(8, 20), l.nom, 14, H.IVOIRE, "gras", 150)
			_texte(r.position + Vector2(162, 20), l.statut, 13, H.OR if l.fort else H.PALE, "texte", 92)
			_texte(r.position + Vector2(257, 20), l.etat, 13, rouge if l.danger else vert, "gras", 76)
		return
	_texte(o + Vector2(0, 36), T.atlas_europe % _annee(), 13, H.OR)
	if code == "":
		_texte(o + Vector2(0, 70), T.puissances_n % [LP.pays().size(), LP.provinces().size()], 20, H.IVOIRE, "titre")
		var t := LP.reseau_total()
		_texte(o + Vector2(0, 94), T.reseau_n % [t.x, t.y], 13, vert)
		for i in d.liste.size():
			var p: Dictionary = d.liste[i]
			var r := Rect2(o + Vector2(174 * (i % 2), 108 + 40 * floori(i / 2.0)), Vector2(168, 36))
			var joue: bool = p.code == camp()
			_case(r, "pays:" + String(p.code), H.OR if joue else H.TRAIT)
			_texte(r.position + Vector2(8, 23), LP.Controle.nom_pays(p.code), 13 if LP.Controle.nom_pays(p.code).length() < 15 else 12, H.OR if joue else H.IVOIRE, "gras", 130)
			_texte(r.position + Vector2(146, 23), str(p.provinces), 14, rouge if p.disputee else vert)
		return
	_bouton(Rect2(cadre.position + Vector2(cadre.size.x - 132, 46), Vector2(112, 30)), T.retour_europe, "europe")
	_texte(o + Vector2(0, 70), LP.Controle.nom_pays(code), 22, H.IVOIRE, "titre", 200)
	_texte(o + Vector2(0, 96), T.lieux_n % [d.lieux, d.isoles, d.sieges], 14, rouge if d.disputee else vert)
	# dix provinces par page ; la France en compte près de quatre-vingt-dix
	var n: int = d.liste.size()
	page = clampi(page, 0, maxi(0, (n - 1) / PAR_PAGE))
	var debut := page * PAR_PAGE
	for i in range(debut, mini(n, debut + PAR_PAGE)):
		var p: Dictionary = d.liste[i]
		var r := Rect2(o + Vector2(0, 108 + 32 * (i - debut)), Vector2(250, 29))
		_case(r, "voir:" + String(p.nom), rouge if p.disputee else H.TRAIT)
		_texte(r.position + Vector2(10, 21), p.nom, 15, H.IVOIRE, "gras", 150)
		_texte(r.position + Vector2(168, 21), "%d %%  %s" % [p.part, "!" if p.disputee else ""], 14, rouge if p.disputee else vert)
		_bouton(Rect2(r.end.x + 6, r.position.y, cadre.size.x - 44 - r.size.x - 6, 29), T.n_lieux % p.lieux, "province:" + String(p.nom))
	if n > PAR_PAGE:
		var y := cadre.end.y - 40
		_bouton(Rect2(o.x, y, 40, 28), "‹", "page:-1")
		_bouton(Rect2(cadre.end.x - 62, y, 40, 28), "›", "page:1")
		_toile.draw_string(H.police("gras"), Vector2(o.x + 40, y + 19), T.page_n % [debut + 1, mini(n, debut + PAR_PAGE), n],
			HORIZONTAL_ALIGNMENT_CENTER, cadre.size.x - 124, 13, H.PALE)

func _annee() -> int:
	var m = _monde()
	return 1607 if m == null else int(Temps.calendrier(Temps.jour(m)).annee)

func _bouton(r: Rect2, texte: String, cle: String) -> void:
	_toile.draw_style_box(H.boite(H.CASE, H.CUIVRE, 4), r)
	_toile.draw_string(H.police("gras"), Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 5), texte,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, H.IVOIRE)
	_touches.append([r, cle])

# Repères de l'Europe : « ! Pays » sur la première province disputée de chaque pays.
func _reperes_des_pays() -> void:
	var pris := [_cadre_atlas()]
	var f := H.police("gras")
	var infos := LP.provinces()
	for c in LP.pays():
		var ancre := ""
		for nom in LP.provinces_du_pays(c):
			if nom in _disputees:
				ancre = nom
				break
		if ancre == "":
			continue
		var texte := " !  " + LP.Controle.nom_pays(c)
		var w := f.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 16
		var p: Vector2 = terrain.ecran(infos[ancre].centre)
		for dy in [0, -31, 31, -56, 56]:
			var r := Rect2(p + Vector2(-w / 2.0, dy - 13), Vector2(w, 26))
			if _libre(r, pris):
				_etiquette(r, texte, 14, Color("102834"), Color("ffab83"), Color("ffab83"))
				pris.append(r)
				_touches.append([r, "pays:" + c])
				break

# Contrat des calques : un nom de province ouvre la fiche de son chef-lieu ; une ligne
# des fronts ou du registre mène au lieu et ouvre sa fiche ; l'atlas change de pays.
func clic(position: Vector2, droit: bool) -> bool:
	if droit or not actif:
		return false
	for t in _touches_atlas + _touches:
		if not t[0].has_point(position):
			continue
		var cle := String(t[1])
		var arg := cle.get_slice(":", 1)
		match cle.get_slice(":", 0):
			"lieu":
				_ouvrir(arg)
			"aller":
				terrain.situer(Lecture.lieu(arg).get("p", terrain.centre), maxf(terrain.zoom, 6.0))
				_ouvrir(arg)
			"pays":
				choisir(arg)
			"europe":
				choisir("")
			"page":
				page += int(arg)
				queue_redraw()
			"fermer":
				action("pays")
			"province":
				choisir(code, arg)
			"voir":
				var id := LP.prioritaire(_monde(), arg)
				terrain.situer(Lecture.lieu(id).get("p", terrain.centre), maxf(terrain.zoom, 6.0))
				_ouvrir(id)
		return true
	# un clic dans le panneau de l'atlas ne part pas sur la carte
	return vue == "pays" and _cadre_atlas().has_point(position)

func _ouvrir(id: String) -> void:
	if scene == null:
		return
	for c in scene.get("calques"):
		if c.has_method("ouvrir") and c.get("montre") != null:
			c.ouvrir(id)
			return
