extends Node2D

# Mode de carte « Provinces » (Z) et « Fronts », repris de pilote180.gd et fronts220.gd :
# bassins des provinces colorés par région (France) ou par pays, provinces disputées
# hachurées de rouge, noms des régions au loin, des provinces dès ×1,4 (avec « ! » si
# disputée, un clic ouvre la fiche du chef-lieu). Fronts : alertes du pays joué, la carte
# va sur la première place menacée. Lit le domaine controle (simulation/controle.gd)
# par lecture_provinces.gd ; rien ici n'écrit l'état.

const LP = preload("res://affichage/lecture_provinces.gd")
const Lecture = preload("res://affichage/lecture.gd")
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
var fronts := false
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

func _ready() -> void:
	add_to_group("provinces_carte")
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
			actif = not (actif and not fronts)
			fronts = false
			# Comme pilote180.gd : la carte recule sur le royaume du pays joué (×0,66).
			if actif and terrain != null:
				terrain.situer(_centre_du_pays(camp()), 0.66)
			queue_redraw()
			return T.provinces_oui if actif else T.provinces_non
		"fronts":
			if actif and fronts:
				actif = false
				fronts = false
				queue_redraw()
				return T.provinces_non
			actif = true
			fronts = true
			alertes = LP.alertes(_monde(), camp())
			if not alertes.is_empty() and terrain != null:
				terrain.situer(Lecture.lieu(alertes[0].lieu).get("p", terrain.centre), 6.0)
			queue_redraw()
			return T.fronts_aucun if alertes.is_empty() else T.fronts_n % alertes.size()
	return ""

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
	var vue := [terrain.centre, terrain.zoom, fronts]
	if vue != _vue or r != _revision:
		if r != _revision:
			_revision = r
			_disputees = LP.disputees(_monde())
			_masque = null
			if fronts:
				alertes = LP.alertes(_monde(), camp())
		_vue = vue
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
	draw_texture_rect(_fond, cadre, false)
	if not _disputees.is_empty():
		if _masque == null:
			_hachures()
		draw_texture_rect(_masque, cadre, false)
	if z < ZOOM_PROVINCES:
		_noms_des_regions()
	elif z < ZOOM_NOMS:
		_noms_des_provinces()
	if fronts:
		_panneau()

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

func _noms_des_provinces() -> void:
	var pris := []
	var f := H.police("gras")
	var infos := LP.provinces()
	var ordre := infos.keys()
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
		_touches.append([r, infos[nom].chef])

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
		_touches.append([r, "!" + String(a.lieu)])

# Contrat des calques : un nom de province ouvre la fiche de son chef-lieu ; une ligne
# du panneau des fronts mène à la place menacée et ouvre sa fiche.
func clic(position: Vector2, droit: bool) -> bool:
	if droit or not actif:
		return false
	for t in _touches:
		if t[0].has_point(position):
			var id := String(t[1]).trim_prefix("!")
			if String(t[1]).begins_with("!"):
				terrain.situer(Lecture.lieu(id).get("p", terrain.centre), maxf(terrain.zoom, 6.0))
			_ouvrir(id)
			return true
	return false

func _ouvrir(id: String) -> void:
	if scene == null:
		return
	for c in scene.get("calques"):
		if c.has_method("ouvrir") and c.get("montre") != null:
			c.ouvrir(id)
			return
