extends Node2D

# Armées vivantes : le dessin de l'ancien jeu (armees.gd, etat_major.gd,
# atlas_militaire.gd, voiles.gd) rebranché sur la partie en cours.
# De loin, un losange au drapeau avec l'effectif ; de près, les figurines en
# colonne le long de la route, le drapeau au vent, le cartouche nom et effectif,
# les tentes à l'arrêt. Les flottes sont les navires gravés. Le calque lit
# l'état (lecture_armees.gd), ne l'écrit jamais, et glisse entre deux pas.
# Contrat des calques : la scène donne terrain, pilote, scene et propose les clics.

const L = preload("res://affichage/lecture_armees.gd")
const LA = preload("res://affichage/lecture_ambiance.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Interface = preload("res://affichage/interface.gd")
const Atlas = preload("res://atlas_militaire.gd")
const Geo = preload("res://geographie.gd")
const T = preload("res://affichage/textes.gd").T
const Tenues = preload("res://affichage/tenues.gd")
const Drapeau = preload("res://affichage/drapeau.gd")
const TM = preload("res://affichage/textes_mer.gd").T
const OR := Color("e9c184")
const IVOIRE := Color("fff0cd")
const CUIVRE := Color("ac8857")
const NUIT := Color("111e2d")
const ROUGE_HOSTILE := Color("d0503c")
const PALE := Color("bfd1cc")
const ECRAN := Rect2(-120, -120, 1840, 1140)
const ZOOM_FIGURINES := 1.6    # en dessous : losanges (à l'arrêt)
const ZOOM_COLONNES := 0.7     # dès ce zoom, une armée en marche montre aussi sa colonne, comme l'ancien jeu
const ZOOM_NOMS := 2.0         # cartouche des autres camps
const COURONNES := ["fra", "ang", "esp", "hol", "por"]   # enseignes gravées de l'ancien jeu

var terrain
var pilote
var scene
var camp := ""
var choisi := ""
var armees: Array = []
var flottes: Array = []
var tempetes: Array = []
var vus := {}          # id -> {p, de, cible, quand, duree, trace, face} : ce qui est dessiné
var zones_clic := []   # [Rect2, id, camp, nom], refait à chaque dessin
var gravure := preload("res://gravures.gd").new()
var voiles := preload("res://voiles.gd").new()
var titre := SystemFont.new()
var gras := SystemFont.new()
var _planches := {}
var _styles := {}
var _pas := -1
var _lu := -1000
var _vue := []
var _temps := 0.0      # horloge des drapeaux et des pas : arrêtée en pause
var _image := 0
var _empreinte := 0
var _teintes: Node2D    # toutes les figurines, celles de l'atelier teintes (tenue_carte.gdshader)
var _a_teindre := []    # figurines dans l'ordre du dessin : [texture, région, pos, largeur, face, couleur]
var _rangs := {}        # tenue « veste|bas|galon » -> rang dans la palette (gardé d'un dessin à l'autre)
var _palette_faite := 0
var _dessus: Node2D     # losanges, cartouches et marques, au-dessus des figurines teintes
var _au_dessus := []    # leur dessin, différé
var toile: CanvasItem = self   # où dessinent _losange, _cartouche, _boite, _pavillon, _marques
var _vue_lieux := []   # sources de vision des places amies, relues une fois par jour
var _vue_cle := []

func _ready() -> void:
	titre.font_names = PackedStringArray(["Georgia", "Liberation Serif", "serif"])
	gras.font_names = PackedStringArray(["Segoe UI", "DejaVu Sans"])
	gras.font_weight = 600
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_teintes = Node2D.new()
	_teintes.material = ShaderMaterial.new()
	_teintes.material.shader = preload("res://affichage/tenue_carte.gdshader")
	_teintes.draw.connect(_dessiner_teintes)
	add_child(_teintes)
	_dessus = Node2D.new()
	_dessus.draw.connect(_dessiner_dessus)
	add_child(_dessus)

func _process(dt: float) -> void:
	if terrain == null or pilote == null:
		return
	var anciens = scene.get("pions") if scene != null else null
	if anciens != null:
		anciens.visible = false      # les carrés de couleur laissent la place
		choisi = anciens.choisi
	var monde = pilote.partie.monde
	var bouge := false
	var t := Time.get_ticks_msec()
	if (monde.tick != _pas and t >= _lu + 100) or t >= _lu + 250:
		bouge = lire(monde, Lecture.camp_du_joueur(monde, pilote.joueur, pilote.mode))
	for id in vus:
		var v: Dictionary = vus[id]
		var p := L.entre(v.de, v.cible, (t - v.quand) / 1000.0, v.duree)
		if p == v.p:
			continue
		if absf(p.x - v.p.x) > 0.01:
			v.face = 1 if p.x > v.p.x else -1
		v.p = p
		if v.trace.is_empty() or p.distance_to(v.trace.back()) > 0.08:
			v.trace = (v.trace + [p]).slice(-400)
		bouge = bouge or ((p - v.vu).length() * terrain.zoom > 0.3 and ECRAN.has_point(terrain.ecran(p)))
	var coule: bool = not pilote.horloge.en_pause
	if coule:
		_temps += dt
	_image += 1
	var vue := [terrain.centre, terrain.zoom, choisi]
	if bouge or vue != _vue or (coule and _image % 2 == 0 and (terrain.zoom >= ZOOM_FIGURINES
			or (terrain.zoom >= ZOOM_COLONNES and armees.any(func(a): return a.marche)))):
		_vue = vue
		queue_redraw()

func _connue(a: Dictionary) -> bool:
	var geo = terrain.get("geo") if terrain != null else null
	return a.camp == camp or geo == null or not geo.disponibles or geo.revele(Geo.km(a.p))

# Relit l'état. Rend vrai si la liste à dessiner a changé (hors positions).
func lire(monde, camp_du_joueur: String) -> bool:
	var maintenant := Time.get_ticks_msec()
	_pas = monde.tick
	_lu = maintenant
	camp = camp_du_joueur
	# Comme l'ancien jeu : les armées des autres camps ne se voient que dans le champ de vision
	# (« ? » dans la bande où on les aperçoit), les flottes pas dans l'inconnu.
	var amis := LA.camps_amis(monde, camp)
	var cle := [floori(LA.Temps.jour(monde)), amis]
	if cle != _vue_cle:
		_vue_cle = cle
		_vue_lieux = L.en_km(LA.sources_lieux(monde, amis))
	armees = L.vues(L.armees(monde, camp), amis, L.en_km(LA.sources_mobiles(monde, amis)) + _vue_lieux)
	flottes = L.flottes(monde).filter(_connue)
	L.identifier(monde, camp, flottes)
	tempetes = Lecture.tempetes(monde)
	var presents := {}
	for a in armees + flottes:
		presents[a.id] = true
		var v: Dictionary = vus.get(a.id, {})
		if v.is_empty():
			# Une colonne déjà en route se déploie derrière sa tête dès la première image.
			var recul: Vector2 = (a.p - (a.vers if a.has("marche") else a.p)).normalized() * 6.0
			v = {"p": a.p, "vu": a.p, "de": a.p, "cible": a.p, "duree": 0.0, "quand": maintenant, "face": -1 if recul.x > 0 else 1,
				"trace": [a.p + recul, a.p] if recul != Vector2.ZERO else []}
			vus[a.id] = v
		elif a.p != v.cible:
			v.duree = L.duree_suivante(v.duree, (maintenant - v.quand) / 1000.0)
			v.de = v.p
			v.cible = a.p
			v.quand = maintenant
		elif not a.get("marche", true):
			v.trace = []
	for id in vus.keys():
		if not presents.has(id):
			vus.erase(id)
	var empreinte := hash([camp, armees.map(func(a): return [a.id, a.get("hommes", 0), a.nom, a.marche, a.siege, a.bataille, a.get("incertain", false)]),
		flottes.map(func(f): return [f.id, f.navires, f.charge, f.chemin.size(), f.vue, f.hostile]), tempetes])
	var change := empreinte != _empreinte
	_empreinte = empreinte
	return change

# ---- Clics et zones ----

# Armée ou flotte sous un point de l'écran, "" sinon ; les dernières dessinées d'abord.
func pion_sous(s: Vector2, seulement_camp := "") -> String:
	for i in range(zones_clic.size() - 1, -1, -1):
		var z: Array = zones_clic[i]
		if z[0].has_point(s) and z.size() > 4 and z[4] and (seulement_camp == "" or z[2] == seulement_camp):
			return zones_clic[i][1]
	return ""

# Rectangles occupés à l'écran (figurines, cartouches, navires), pour les noms de lieux.
func zones() -> Array:
	return zones_clic.map(func(z): return z[0])

# Contrat des calques : un clic gauche sur une armée ou une flotte du joueur la choisit.
func clic(position: Vector2, droit: bool) -> bool:
	if droit or camp == "":
		return false
	var id := pion_sous(position, camp)
	if id == "":
		choisi = ""
		return false
	choisi = id
	if scene != null and scene.get("pions") != null:
		scene.pions.choisir(id)
		for z in zones_clic:
			if z[1] == id:
				scene.interface.annoncer(T.choisie % z[3])
				break
	queue_redraw()
	return true

# ---- Dessin ----

func _draw() -> void:
	zones_clic.clear()
	_a_teindre.clear()
	_au_dessus.clear()
	if _teintes != null:
		_teintes.queue_redraw()
		_dessus.queue_redraw()
	if terrain == null:
		return
	var z: float = terrain.zoom
	_mer(z)
	var au_lieu := {}     # combien d'armées déjà dessinées à l'arrêt en chaque lieu
	var cartouches := []  # dessinés après toutes les figurines, pour rester lisibles
	var gardes := []      # gardes aux portes, posées après les colonnes
	var anneau := []      # celui de l'armée choisie, par-dessus les colonnes
	for a in armees:
		var v: Dictionary = vus[a.id]
		v.vu = v.p
		var s: Vector2 = terrain.ecran(v.p)
		if not ECRAN.has_point(s):
			continue
		if a.compagnie:
			_pastille(a, s, z)
			continue
		if a.get("incertain", false):
			# Aperçue au loin : ni effectif ni enseigne (etat_major.gd:367).
			draw_circle(s, 8, NUIT, true, -1, true)
			draw_string(gras, s + Vector2(-_largeur(gras, "?", 14) * 0.5, 5), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, OR)
			continue
		var a_moi: bool = a.camp == camp
		var nombre: String = Interface.nombre(a.hommes) if a.has("hommes") else ""
		var en_route: bool = a.marche or v.p.distance_to(v.cible) > 0.05
		var cle: String = a.lieu if a.lieu != "" and not en_route else a.id
		var n := int(au_lieu.get(cle, 0))
		au_lieu[cle] = n + 1
		if a.id == choisi:
			anneau = [a, s, en_route]
		# Cartouche ou losange au-dessus du lieu (etat_major.gd, fanion) ; au dézoom,
		# la seconde armée d'un même lieu passe dessous ; les suivantes s'empilent.
		var f := _fanion(s, z, a.lieu != "" and not en_route)
		if n == 1 and z < 0.7:
			f = s + Vector2(0, 29)
		elif n > 0:
			f.y -= 42.0 * n
		if z < ZOOM_FIGURINES:
			if en_route and z >= ZOOM_COLONNES:
				# De loin, la colonne marche sous son losange (etat_major.gd, fanion).
				var petite := lerpf(0.36, 0.55, inverse_lerp(ZOOM_COLONNES, ZOOM_FIGURINES, z)) * (1.0 if a_moi else 0.85)
				_colonne(a, v, s, petite, z)
				f = s + Vector2(0, -maxf(44.0, 36.0 + 72.0 * petite) - 42.0 * n)
			var nom: String = a.nom if (a_moi and z >= 0.7) else ""
			var chiffre: String = nombre if (a_moi or z >= 0.9) else ""
			_au_dessus.append(func():
				_zone(_losange(f, _drapeau(a), nom, chiffre, a.id == choisi, a_moi), a)
				_marques(a, f + Vector2(0, -27)))
			continue
		var k := 1.0 if a_moi else 0.85
		if en_route:
			var e := clampf(0.5 + 0.017 * z, 0.55, 1.5) * k
			_colonne(a, v, s, e, z)
			f = s + Vector2(0, -(44.0 + 72.0 * e) - 42.0 * n)
		elif a.lieu != "" and (a.id == choisi or (z >= 2.5 and n == 0)):
			# La garde aux portes : pour l'armée choisie, ou de près (etat_major.gd:399).
			gardes.append([a, s, f, clampf(0.84 + 0.018 * z, 0.85, 1.32) * k])
		elif not a_moi and z < ZOOM_NOMS:
			# Sans garde ni cartouche, l'armée d'un autre camp garde son fanion (etat_major.gd:362).
			_fanion_seul(a, s)
		cartouches.append([f, a, nombre, a_moi])
	if not anneau.is_empty():
		_anneau(anneau[0], anneau[1], z, anneau[2])
	var obstacles := _obstacles()
	for g in gardes:
		var r := _garde(g[0], g[1], g[2], g[3], z, obstacles)
		if r.has_area():
			obstacles.append(r)
	for c in cartouches:
		_au_dessus.append(func():
			if c[3] or z >= ZOOM_NOMS:
				_zone(_cartouche(c[0], c[1], c[2], c[3]), c[1])
			_marques(c[1], c[0] + Vector2(0, -30)))

# Losanges, cartouches et marques par-dessus les figurines teintes.
func _dessiner_dessus() -> void:
	toile = _dessus
	for f in _au_dessus:
		f.call()
	toile = self

# Hauteur du cartouche au-dessus de l'armée (etat_major.gd, fanion) : plus haut sur
# une ville au zoom moyen, pour ne pas couvrir sa gravure ; 44 px hors d'un lieu.
static func _fanion(s: Vector2, z: float, dans_un_lieu: bool) -> Vector2:
	if not dans_un_lieu:
		return s + Vector2(0, -44)
	var haut := 40.0 + 38.0 * smoothstep(0.82, 2.45, z) * (1.0 - smoothstep(6.0, 11.0, z))
	return s + Vector2(0, -maxf(haut, z * 1.96 + 36.0))

# Anneau de l'armée choisie, en quatre arcs dorés (etat_major.gd:370) : le rayon suit
# le zoom et la taille de la ville ; montré au dézoom, en marche ou de très près.
func _anneau(a: Dictionary, s: Vector2, z: float, en_route: bool) -> void:
	if not (z < ZOOM_FIGURINES or en_route or z >= 9.0):
		return
	var rayon := maxf(13.0, minf(z * 2.4, 33.0))
	if not en_route and a.lieu != "":
		rayon = maxf(rayon, z * (a.taille * 0.55 + 0.55))
	for i in 4:
		var angle := TAU * (i + 0.5) * 0.25
		draw_arc(s, rayon, angle - 0.28, angle + 0.28, 15, Color("451d0dbc"), 4.0, true)
		draw_arc(s, rayon, angle - 0.28, angle + 0.28, 15, Color("ffe097"), 1.9, true)

# Fanion d'une armée d'un autre camp : un point, une hampe et son enseigne.
func _fanion_seul(a: Dictionary, p: Vector2) -> void:
	draw_circle(p, 5, NUIT, true, -1, true)
	draw_circle(p, 3, OR, true, -1, true)
	draw_line(p, p - Vector2(0, 24), NUIT, 3, true)
	draw_line(p, p - Vector2(0, 24), OR, 1, true)
	draw_texture_rect(_drapeau(a), Rect2(p - Vector2(0, 23), Vector2(28, 14)), false)
	_zone(Rect2(p - Vector2(6, 25), Vector2(36, 31)), a)

# Compagnie libre : pastille « C », dorée et nommée sous contrat avec le joueur (etat_major.gd:349).
func _pastille(a: Dictionary, s: Vector2, z: float) -> void:
	if z < 0.7:
		return
	var q := s + Vector2(29, -23)
	var ton := OR if a.recrue else PALE
	draw_line(s, q, CUIVRE, 1.0, true)
	draw_circle(q, 10.0, NUIT, true, -1, true)
	draw_arc(q, 10.0, 0, TAU, 20, ton, 1.6, true)
	draw_string(titre, q + Vector2(-_largeur(titre, "C", 13) * 0.5, 5), "C", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ton)
	var r := Rect2(q - Vector2(11, 11), Vector2(22, 22))
	if a.recrue:
		var l := _largeur(gras, a.nom, 14)
		draw_string_outline(gras, q + Vector2(-l * 0.5, -16), a.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, NUIT)
		draw_string(gras, q + Vector2(-l * 0.5, -16), a.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, OR)
		r = r.merge(Rect2(q + Vector2(-l * 0.5, -30), Vector2(l, 16)))
	zones_clic.append([r, a.id, a.camp, a.nom, false])

# Ce que la garde ne doit pas couvrir : la gravure et la plaque de chaque ville dessinée.
func _obstacles() -> Array:
	var r := []
	for c in scene.get("calques") if scene != null and scene.get("calques") is Array else []:
		if is_instance_valid(c) and c != self and c.get("poses") is Array:
			for pose in c.poses:
				for cle in ["dessin", "plaque"]:
					if pose.get(cle) is Rect2 and pose[cle].has_area():
						r.append(pose[cle])
	return r

func _zone(r: Rect2, a: Dictionary) -> void:
	zones_clic.append([r, a.id, a.camp, a.nom, a.get("genre", "armee") != "compagnie"])

func _boite(r: Rect2, fond: Color, bord: Color, rayon := 4) -> void:
	var cle := [fond, bord, rayon]
	if not _styles.has(cle):
		var st := StyleBoxFlat.new()
		st.bg_color = fond
		st.border_color = bord
		st.set_border_width_all(1)
		st.set_corner_radius_all(rayon)
		st.shadow_color = Color("02090d70")
		st.shadow_size = 6
		st.shadow_offset = Vector2(0, 2)
		_styles[cle] = st
	toile.draw_style_box(_styles[cle], r)

func _largeur(police: Font, texte: String, corps: int) -> float:
	return police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x

# Enseigne du camp : gravée pour les couronnes de l'ancien jeu, aux couleurs du camp sinon.
func _drapeau(a: Dictionary) -> Texture2D:
	if a.camp in COURONNES:
		return gravure.enseigne(a.camp)
	var cle := "enseigne_%s_%s" % [a.fond.to_html(false), a.bord.to_html(false)]
	if gravure.images.has(cle):
		return gravure.images[cle]
	var contour := 'd="M2 2H93L81 24 93 46H2Z"'
	return gravure.planche(cle, 96, 48, '<path fill="#%s" %s/><path fill="#%s" d="M22 3H31V20H82L80 24 82 28H31V45H22V28H3V20H22Z"/><path fill="none" stroke="#6a361e" stroke-width="3" %s/>'
		% [a.fond.to_html(false), contour, a.bord.to_html(false), contour])

# Drapeau au vent, en bandes à arêtes partagées (armees.gd, pavillon).
func _pavillon(im: Texture2D, pos: Vector2, w: float, t: float) -> void:
	var a := pos
	var teinte := Color.WHITE
	var h := Vector2(0, w * 0.5)
	for i in 12:
		var f := float(i + 1) / 12.0
		var phase := f * TAU - t * 3.0
		var b := pos + Vector2(f * w, 0.5 * w * f * (0.09 + 0.105 * sin(phase)))
		var couleur := Color.WHITE.darkened(0.1 + 0.085 * cos(phase))
		var u := float(i) / 12.0
		toile.draw_polygon(PackedVector2Array([a, b, b + h, a + h]), PackedColorArray([teinte, couleur, couleur, teinte]),
			PackedVector2Array([Vector2(u, 0), Vector2(f, 0), Vector2(f, 1), Vector2(u, 1)]), im)
		a = b
		teinte = couleur

# Losange au drapeau, nom et effectif (atlas_militaire.gd, pion). Rend la zone occupée.
func _losange(f: Vector2, drapeau: Texture2D, nom: String, nombre: String, actif: bool, a_moi: bool) -> Rect2:
	var bord := IVOIRE if actif else (OR if a_moi else CUIVRE)
	var texte := _largeur(titre, nom, 16)
	var chiffres := _largeur(gras, nombre, 15)
	var largeur := 45.0 + chiffres + texte + (14.0 if texte > 0.0 else 0.0)
	var k := 1.0 if a_moi else 0.8
	var centre := f - Vector2((largeur - 23.0) * 0.5, 0) if nombre != "" else f
	if nombre != "":
		_boite(Rect2(centre + Vector2(3, -13), Vector2(largeur - 3.0, 26)), NUIT, bord, 3)
	var coins := PackedVector2Array([centre + Vector2(-23, 0) * k, centre + Vector2(0, -20) * k, centre + Vector2(23, 0) * k, centre + Vector2(0, 20) * k])
	toile.draw_colored_polygon(coins, Color("204673") if actif else NUIT)
	coins.append(coins[0])
	toile.draw_polyline(coins, bord, 2.0, true)
	_pavillon(drapeau, centre - Vector2(13, 7) * k, 26.0 * k, 0.0)
	if nom != "":
		toile.draw_string(titre, centre + Vector2(29, 5), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, IVOIRE)
	if nombre != "":
		toile.draw_string(gras, centre + Vector2(largeur - chiffres - 9.0, 5), nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, OR if a_moi else IVOIRE)
	return Rect2(centre - Vector2(23, 20), Vector2(largeur + 23.0 if nombre != "" else 46.0, 40))

# Cartouche bleu nuit : petit drapeau, nom, effectif (etat_major.gd, colonne).
func _cartouche(f: Vector2, a: Dictionary, nombre: String, a_moi: bool) -> Rect2:
	var w := maxf(150.0, _largeur(titre, a.nom, 17) + _largeur(gras, nombre, 15) + 78.0)
	var r := Rect2(f - Vector2(w * 0.5, 17), Vector2(w, 34))
	var bord := OR if (a_moi or a.id == choisi) else CUIVRE
	toile.draw_colored_polygon([f + Vector2(-9, 16), f + Vector2(9, 16), f + Vector2(0, 25)], bord)
	_boite(r, NUIT, bord)
	toile.draw_line(r.position + Vector2(9, 6), r.position + Vector2(9, 29), OR, 1.6, true)
	_pavillon(_drapeau(a), r.position + Vector2(10, 7), 32.0, 0.0)
	toile.draw_string(titre, r.position + Vector2(50, 23), a.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, IVOIRE)
	toile.draw_string(gras, Vector2(r.end.x - 12.0 - _largeur(gras, nombre, 15), f.y + 5.0), nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, OR)
	return r

# Siège tenu (tour crénelée) ou bataille en cours (sabres croisés), au-dessus de l'armée.
func _marques(a: Dictionary, p: Vector2) -> void:
	if not (a.siege or a.bataille):
		return
	toile.draw_circle(p, 14.0, Color("7a1f1c") if a.bataille else NUIT, true, -1, true)
	toile.draw_arc(p, 14.0, 0, TAU, 28, OR, 1.6, true)
	if a.bataille:
		for sens in [-1.0, 1.0]:
			var pointe := p + Vector2(-7.5 * sens, -8.5)
			var garde := p + Vector2(3.5 * sens, 3.0)
			var d := (garde - pointe).normalized()
			toile.draw_line(pointe, garde, IVOIRE, 2.4, true)
			toile.draw_line(garde - d.orthogonal() * 4.0, garde + d.orthogonal() * 4.0, OR, 2.2, true)
			toile.draw_line(garde, garde + d * 4.0, OR, 2.6, true)
			toile.draw_circle(garde + d * 5.0, 1.6, OR, true, -1, true)
	else:
		toile.draw_rect(Rect2(p + Vector2(-5, -3), Vector2(10, 9)), IVOIRE)
		for x in [-6, -1, 4]:
			toile.draw_rect(Rect2(p + Vector2(x, -7), Vector2(3, 4)), IVOIRE)

# Planche de figurines de art_militaire/ (17 poses de 160 px, la dernière au repos).
func _planche(prefixe: String, nom: String) -> Texture2D:
	var cle := prefixe + nom
	if not _planches.has(cle):
		var im := Image.new()
		var octets := FileAccess.get_file_as_bytes("res://art_militaire/%s.png" % cle)
		if not octets.is_empty() and im.load_png_from_buffer(octets) == OK:
			im.generate_mipmaps()
			_planches[cle] = ImageTexture.create_from_image(im)
		else:
			_planches[cle] = null
	return _planches[cle]

func _figurine(a: Dictionary, nom: String, ligne: int, pose: int, pos: Vector2, largeur: float, face: int, actif := false, tenue := {}) -> void:
	var im := _planche(a.prefixe, nom)
	draw_set_transform(pos, 0, Vector2(largeur / 80.0, largeur / 80.0 * 0.32))
	draw_circle(Vector2(3, 2), 19, Color("26170990"), true, -1, true)
	if actif:
		# Demi-anneau doré sous chaque rang de l'armée choisie (armees.gd:380).
		draw_arc(Vector2.ZERO, 18, 0, PI, 12, OR, 2.0, true)
	draw_set_transform(Vector2.ZERO)
	# Les figurines passent toutes par le nœud des tenues, dans l'ordre du tri, pour que les
	# régiments de l'atelier (teints) et les autres se recouvrent comme sur le terrain.
	var region := Rect2(pose * 160, ligne * 160, 160, 160)
	var teinte := Tenues.empilee("carte-" + nom) if not tenue.is_empty() else null
	if teinte != null:
		var cle := "%s|%s|%s" % [tenue.veste, tenue.bas, tenue.passement]
		if not _rangs.has(cle) and _rangs.size() < 255:
			_rangs[cle] = _rangs.size()
		_a_teindre.append([teinte, region, pos, largeur, face, Color(int(_rangs.get(cle, 0)) / 255.0, 0, 0, 1)])
	elif im != null:
		# Les camps sans planche à eux portent la planche ivoire, teintée à leur couleur.
		_a_teindre.append([im, region, pos, largeur, face, Color.WHITE])
	else:
		draw_set_transform(pos, 0, Vector2(face, 1))
		draw_rect(Rect2(-largeur * 0.12, -largeur * 0.5, largeur * 0.24, largeur * 0.5), a.fond)
		draw_set_transform(Vector2.ZERO)

func _tenue(a: Dictionary, i: int) -> Dictionary:
	var t: Array = a.get("tenues", [])
	return t[i] if i < t.size() else {}

# Drapeau porté en tête : celui du premier régiment de l'atelier (V250, armees.gd:383),
# sinon l'enseigne du camp.
func _enseigne(a: Dictionary) -> Texture2D:
	var t: Dictionary = a.get("enseigne", {})
	var tex: Texture2D = Drapeau.texture(t) if not t.is_empty() else null
	return tex if tex != null else _drapeau(a)

# Figurines teintes, sur le nœud des tenues (palette refaite si les tenues changent).
func _dessiner_teintes() -> void:
	if _a_teindre.is_empty():
		return
	if _rangs.size() != _palette_faite:
		_palette_faite = _rangs.size()
		var liste := []
		liste.resize(_rangs.size())
		for c in _rangs:
			var p: PackedStringArray = c.split("|")
			liste[_rangs[c]] = {"veste": p[0], "bas": p[1], "passement": p[2]}
		_teintes.material.set_shader_parameter("palette", Tenues.palette(liste))
		_teintes.material.set_shader_parameter("tenues", float(liste.size()))
	for f in _a_teindre:
		var largeur: float = f[3]
		_teintes.draw_set_transform(f[2], 0, Vector2(f[4], 1))
		_teintes.draw_texture_rect_region(f[0], Rect2(-largeur * 0.5, -largeur * 0.9, largeur, largeur), f[1], f[5])
	_teintes.draw_set_transform(Vector2.ZERO)

# Colonne en marche : les rangs suivent la trace de la tête (armees.gd, colonne).
func _colonne(a: Dictionary, v: Dictionary, tete: Vector2, e: float, z: float) -> void:
	var a_moi: bool = a.camp == camp
	# Comme l'ancien jeu (armees.gd:322) : 3 rangs de loin, 6 de près, 40 de très près.
	var maximum := mini(a.rangs.size(), (3 if z < 5.0 else (6 if z < 14.0 else 40)) if a_moi else (2 if z < 5.0 else 4))
	var points := PackedVector2Array([tete])
	var longueur := 0.0
	for i in range(v.trace.size() - 2, -1, -1):
		var q: Vector2 = terrain.ecran(v.trace[i])
		var ecart := q.distance_to(points[-1])
		if ecart > 0.05:
			longueur += ecart
			points.append(q)
		if longueur > maximum * 86.0 * e:
			break
	var voulu := maximum * 86.0 * e
	if longueur < voulu:
		var arriere: Vector2 = (points[-1] - points[-2]).normalized() if points.size() > 1 else (tete - terrain.ecran(a.vers)).normalized()
		if arriere == Vector2.ZERO:
			arriere = Vector2(-v.face, 0)
		points.append(points[-1] + arriere * (voulu - longueur + 1.0))
	var rangs := []
	var segment := 0
	var avance := 0.0
	var direction := Vector2(v.face, 0)
	for i in maximum:
		var p := tete
		while segment + 1 < points.size():
			var d := points[segment].distance_to(points[segment + 1])
			if avance <= d:
				p = points[segment].lerp(points[segment + 1], avance / d)
				direction = (points[segment] - points[segment + 1]).normalized()
				break
			segment += 1
			avance -= d
		if i > 0 and segment + 1 >= points.size():
			break
		var cheval: bool = a.rangs[i] in ["cuirassiers", "legers"]
		var face := -1 if direction.x < 0 else 1
		var n := (2 if z >= 5.0 else 1) if cheval else 3
		for l in n:
			var decalage := (l - (n - 1) * 0.5) * (38.0 if cheval else 20.0) * e
			var pos := p + decalage * Vector2(-face * (0.66 + 0.38 * absf(direction.y)), 0.72 * absf(direction.x) + 0.12)
			rangs.append([pos, a.rangs[i], (i + l) % 4, (int(_temps * (18 if cheval else 12)) + i * 3 + l) % 16, face, _tenue(a, i)])
		avance += (67.0 if cheval else 48.0) * e
	rangs.sort_custom(func(x, y): return x[0].y < y[0].y)
	for r in rangs:
		_figurine(a, r[1], r[2], r[3], r[0], 80.0 * e, r[4], a.id == choisi, r[5])
	if a_moi or z < ZOOM_NOMS:
		_zone(Rect2(tete - Vector2(40, 76) * e, Vector2(80, 84) * e), a)
	if z >= 2.5:
		var haut := tete + Vector2(23, -72) * e
		var drapeau := _enseigne(a)
		_au_dessus.append(func():
			toile.draw_line(haut, tete + Vector2(23, -4) * e, OR, 2, true)
			_pavillon(drapeau, haut, 50.0 * e, _temps))

# À l'arrêt dans un lieu : la hampe et son drapeau, un cavalier, deux ou trois
# fantassins, aux portes, à droite ou à gauche selon la place libre pour ne masquer
# ni le nom ni la gravure de la ville ; le camp de très près (etat_major.gd, garde).
# Rend la place prise (Rect2() si aucune n'est libre : pas de garde, comme l'ancien jeu).
func _garde(a: Dictionary, s: Vector2, f: Vector2, e: float, z: float, obstacles: Array) -> Rect2:
	var ecart := maxf(49.0, z * (a.taille * 0.55 + 0.55))
	var ancre := Vector2.INF
	var sens := 1
	var place := Rect2()
	for face in [1, -1]:
		var q := s + Vector2(face * (ecart + 39.0 * e), maxf(15.0 * e, 86.0 * e - absf(f.y - s.y) + 22.0))
		var r := Rect2(q + Vector2(-39, -83) * e, Vector2(82, 98) * e)
		if z >= 9.0:
			r = r.expand(q + Vector2(face * 117.0, 0) * e)
		if Rect2(6, 81, 1588, 811).encloses(r) and not obstacles.any(func(o): return o.intersects(r)):
			ancre = q
			sens = face
			place = r
			break
	if ancre == Vector2.INF:
		return Rect2()
	if z >= 9.0:
		Atlas.camp(self, ancre + Vector2(76 * sens, -5) * e, e, a.fond)
	else:
		draw_set_transform(ancre + Vector2(0, 4) * e, 0, Vector2(1.0, 0.28) * e)
		draw_circle(Vector2.ZERO, 39, Color("39241477"), true, -1, true)
		draw_set_transform(Vector2.ZERO)
	var hampe := ancre + Vector2(-14 * sens, -80) * e
	var drapeau := _enseigne(a)
	_au_dessus.append(func():   # au-dessus des figurines, sous les cartouches posés ensuite
		toile.draw_line(hampe, hampe + Vector2(0, 80) * e, Color("392315"), 3.0, true)
		toile.draw_line(hampe, hampe + Vector2(0, 80) * e, OR, 1.0, true)
		toile.draw_circle(hampe, 2.5, OR, true, -1, true)
		_pavillon(drapeau, hampe + Vector2(-42 if sens < 0 else 0, 3) * e, 46.0 * e, _temps))
	var monte := range(a.rangs.size()).filter(func(i): return a.rangs[i] in ["cuirassiers", "legers"])
	var pied := range(a.rangs.size()).filter(func(i): return not a.rangs[i] in ["cuirassiers", "legers"])
	if not monte.is_empty():
		_figurine(a, a.rangs[monte[0]], 0, 0, ancre + Vector2(6 * sens, 0) * e, 80.0 * e, sens, false, _tenue(a, monte[0]))
	if not pied.is_empty():
		for i in (3 if z >= 9.0 else 2):
			_figurine(a, a.rangs[pied[0]], 0, 0, ancre + Vector2((-22 + 17 * i) * sens, 5 + 3 * i) * e, 65.0 * e, sens, false, _tenue(a, pied[0]))
	_zone(Rect2(ancre + Vector2(-39, -83) * e, Vector2(82, 98) * e), a)
	return place

# Tempêtes, puis les navires gravés (voiles.gd), qui roulent sur la houle.
func _mer(z: float) -> void:
	for t in tempetes:
		var r: float = maxf(t.r * z, 10.0)
		var c: Vector2 = terrain.ecran(t.p)
		draw_circle(c, r, Color(0.25, 0.27, 0.32, 0.35))
		draw_arc(c, r, 0, TAU, 48, Color(0.85, 0.88, 0.92, 0.6), 2.0)
		draw_arc(c, r * 0.55, 0.5, 4.5, 24, Color(0.85, 0.88, 0.92, 0.6), 2.0)
	for f in flottes:
		var v: Dictionary = vus[f.id]
		v.vu = v.p
		var s: Vector2 = terrain.ecran(v.p)
		# Le cap en pointillé, le sillage et l'ombre sont dessinés dessous, par 38_mer.gd.
		if not ECRAN.has_point(s):
			continue
		var a_moi: bool = f.camp == camp
		var w := clampf(30.0 + 7.0 * z, 34.0, 92.0) * (1.25 if a_moi else 1.0)
		var houle := Vector2(0, 0.02 * w * sin(_temps * 1.4 + s.x * 0.05))
		if f.id == choisi:
			draw_arc(s, w * 0.6, 0, TAU, 32, Color("ffe097"), 2.0, true)
		draw_set_transform(s + houle, 0, Vector2(v.face, 1))
		draw_texture_rect(voiles.batiment(gravure, f.fond, f.charge), Rect2(-w * 0.5, -w * 0.5, w, w * 0.75), false)
		draw_set_transform(Vector2.ZERO)
		var zone := Rect2(s - Vector2(w, w) * 0.5, Vector2(w, w * 0.75))
		var ennemie: bool = f.get("hostile", false) and f.get("vue", true)
		if a_moi or z >= ZOOM_NOMS or ennemie:
			# Loin des yeux du camp : « Voiles inconnues » ; une flotte ennemie a le liseré rouge.
			var texte: String = f.nom + (" · %d" % f.navires if a_moi else "") if f.get("vue", true) else TM.voiles_inconnues
			var l := _largeur(titre, texte, 15) + 18.0
			var r := Rect2(s + Vector2(-l * 0.5, w * 0.3), Vector2(l, 24))
			_boite(r, NUIT, OR if a_moi else (ROUGE_HOSTILE if ennemie else CUIVRE))
			draw_string(titre, r.position + Vector2(9, 17), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, IVOIRE)
			zone = zone.merge(r)
		zones_clic.append([zone, f.id, f.camp, f.nom if f.get("vue", true) else TM.voiles_inconnues, true])
