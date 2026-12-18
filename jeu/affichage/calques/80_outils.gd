extends Node2D

# Outils de carte repris de cartographe.gd et etat_major.gd (navigation) :
# mode de carte Auto / Relief / Pays, routes, mesure à vol d'oiseau,
# cadrages, et l'échelle nommée avec sa règle en km près des boutons de carte.
# Les écrans Vues et Chercher s'en servent par le groupe « outils_carte ».
# Rien ici ne touche l'état du jeu : seulement la vue.

const H = preload("res://affichage/theme.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Sieges = preload("res://simulation/sieges.gd")
const LL = preload("res://affichage/lecture_lieu.gd")
const Donnees = preload("res://simulation/donnees.gd")
const T = preload("res://affichage/textes_outils.gd").T

const MODES := ["auto", "relief", "pays"]      # geo.politique -1, 0, 1
const ECHELLE := Rect2(1236, 846, 246, 42)
const BANDEAU := Rect2(539, 64, 522, 45)
const LEGENDE := Rect2(22, 128, 373, 66)       # légende des altitudes (K), sous le cartouche des étapes
# Cadrages : centre sur la carte (km relatifs à Paris) et zoom.
const CADRAGES := {"europe": [Vector2(0, 0), 0.5], "ameriques": [Vector2(-7300, 1350), 0.38]}

var terrain
var pilote
var scene
var mesurer := false
var courbes := false
var bornes: Array[Vector2] = []     # points de mesure, sur la carte
var repere := Vector2.INF            # lieu trouvé par la recherche, épinglé un moment
var _fin_repere := 0
var _vue := []

func _ready() -> void:
	add_to_group("outils_carte")

func _process(_dt: float) -> void:
	if terrain == null:
		return
	var vue := [terrain.centre, terrain.zoom, mesurer, bornes.size(), courbes]
	# Pendant la mesure, le second point suit la souris.
	if repere != Vector2.INF and Time.get_ticks_msec() > _fin_repere:
		repere = Vector2.INF
		vue.append(0)
	if vue != _vue or (mesurer and bornes.size() == 1):
		_vue = vue
		queue_redraw()

func mode() -> String:
	return MODES[terrain.geo.politique + 1]

func routes() -> bool:
	return terrain.paysage.routes

# Touches : M fait tourner le mode, V les routes, K les courbes, D la mesure,
# P la capitale (Paris pour la France), O Rouen, L Lyon, J l'Atlas ; Échap referme la mesure.
# Seule porte des écrans et des touches : rend le texte à annoncer, ou "".
func action(cle: String) -> String:
	match cle:
		"vue":
			# Même ordre que l'ancien jeu : Auto, Pays, Relief.
			return action({"auto": "pays", "pays": "relief", "relief": "auto"}[mode()])
		"auto", "relief", "pays":
			terrain.geo.politique = MODES.find(cle) - 1
			terrain.actualiser()
			terrain.paysage.camera(true)
			return T["mode_" + cle]
		"routes":
			terrain.paysage.routes = not terrain.paysage.routes
			terrain.paysage.camera(true)
			return T.routes_oui if routes() else T.routes_non
		"mesurer":
			mesurer = not mesurer
			bornes.clear()
			return T.mesure_debut if mesurer else ""
		"courbes":
			# Feuille topographique de l'ancien jeu (campagne.gd, « courbes ») :
			# courbes de 100 m, maîtresses de 500 m, légende des altitudes.
			courbes = not courbes
			terrain.geo.mat.set_shader_parameter("courbes", courbes)
			terrain.invalider_relief()
			queue_redraw()
			return T.courbes_oui if courbes else T.courbes_non
		"capitale":
			var id := capitale()
			if id == "":
				return ""
			terrain.situer(Lecture.lieu(id).p, 3.0)
			return T.rejoint % Lecture.lieu(id).nom
		"paris", "rouen", "lyon":
			# Cadrages de l'ancien jeu (campagne.gd, touches P, O, L).
			terrain.situer(Lecture.lieu(cle).p, 3.0)
		"region", "local":
			# Comme pilote180.gd : zoom ×6, ou ×10 (×18 si on est déjà de près), au centre.
			terrain.situer(terrain.centre, 6.0 if cle == "region" else (18.0 if terrain.zoom >= 8.0 else 10.0))
		"europe", "ameriques":
			terrain.situer(CADRAGES[cle][0], CADRAGES[cle][1])
		"compagnie":
			var c := Lecture.compagnie_du_joueur(pilote.partie.monde, pilote.joueur) if pilote != null else {}
			var l := Lecture.lieu(str(c.get("lieu", "")))
			if l.is_empty():
				return T.sans_compagnie
			terrain.situer(l.p, 3.0)
	return ""

# Capitale du camp joué : la couronne, ou celle qui emploie la compagnie
# (sans contrat, le maître du lieu de levée), sinon Paris.
func capitale() -> String:
	var monde = pilote.partie.monde if pilote != null else null
	var camp := ""
	if monde != null and pilote.mode == "couronne":
		camp = Lecture.camp_du_joueur(monde, pilote.joueur, "couronne")
	elif monde != null:
		var c := Lecture.compagnie_du_joueur(monde, pilote.joueur)
		if not c.is_empty():
			camp = LL.employeur(monde, str(c.id))
			if camp == "":
				camp = Sieges.maitre(monde, str(c.get("origine", "")))
	var p: Dictionary = Donnees.lire("puissances").puissances
	var id := str(p.get(camp, {}).get("capitale", "paris"))
	return id if not Lecture.lieu(id).is_empty() else ""

# Centre la carte sur un point (recherche d'un lieu) et ouvre la fiche du lieu
# si on la donne, comme cartographe.gd. Le lieu reste épinglé six secondes.
func situer(p: Vector2, zoom := 5.0, lieu := "") -> void:
	terrain.situer(p, zoom)
	repere = p
	_fin_repere = Time.get_ticks_msec() + 6000
	queue_redraw()
	if lieu != "" and scene != null:
		for c in scene.get("calques"):
			if c.has_method("ouvrir") and c.get("montre") != null:
				c.ouvrir(lieu)
				break

# Contrat des calques : pendant la mesure, le clic gauche pose les bornes.
# Le clic droit efface la mesure en cours (et ne part pas en ordre de marche).
func clic(position: Vector2, droit: bool) -> bool:
	if not mesurer:
		return false
	if droit:
		bornes.clear()
		return true
	if bornes.size() == 2:
		bornes.clear()
	bornes.append(terrain.carte(position))
	return true

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if e.keycode == KEY_V:
		_annoncer(action("routes"))
	elif e.keycode == KEY_M:
		_annoncer(action("vue"))
	elif scene != null and is_instance_valid(scene.get("ecran")):
		return      # les touches de carte suivantes attendent qu'on revienne à la carte
	elif e.keycode == KEY_J:
		if scene != null and scene.has_method("ouvrir_ecran"):
			scene.ouvrir_ecran("atlas")
	elif e.keycode == KEY_K:
		_annoncer(action("courbes"))
	elif e.keycode == KEY_D and not e.ctrl_pressed:
		# Touche D de l'ancien jeu (cartographe.gd) : la mesure.
		_annoncer(action("mesurer"))
	elif e.keycode == KEY_P and not e.ctrl_pressed:
		_annoncer(action("capitale"))
	elif e.keycode == KEY_O and not e.ctrl_pressed:
		_annoncer(action("rouen"))
	elif e.keycode == KEY_L and not e.ctrl_pressed:
		_annoncer(action("lyon"))
	elif e.keycode == KEY_ESCAPE and mesurer:
		action("mesurer")
	else:
		return
	get_viewport().set_input_as_handled()

func _annoncer(texte: String) -> void:
	if texte != "" and scene != null and scene.get("interface") != null:
		scene.interface.annoncer(texte)

# Distance à vol d'oiseau entre deux points de la carte, en km.
func distance(a: Vector2, b: Vector2) -> float:
	return terrain.geo.km(a).distance_to(terrain.geo.km(b))

# Pas de la règle : 1, 2 ou 5 fois une puissance de dix, au plus « largeur ».
static func intervalle(largeur: float) -> float:
	var p := pow(10.0, floorf(log(maxf(largeur, 0.001)) / log(10.0)))
	for m in [5.0, 2.0, 1.0]:
		if m * p <= largeur:
			return m * p
	return p

static func nom_echelle(zoom: float) -> String:
	return T.royaumes if zoom < 0.707 else (T.campagne if zoom < 11.314 else T.terrain)

static func km_texte(km: float) -> String:
	return (T.km % km).replace(".", ",")

func _draw() -> void:
	if terrain == null:
		return
	var gras := H.police("gras")
	# Échelle nommée et règle graduée qui suit la projection.
	H.ecrin(self, ECHELLE)
	var nom := "%s  ×%s" % [nom_echelle(terrain.zoom), str(snappedf(terrain.zoom, 0.01)).replace(".", ",")]
	draw_string(gras, ECHELLE.position + Vector2(10, 26), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, H.IVOIRE)
	var largeur := distance(terrain.centre, terrain.centre + Vector2.RIGHT * 60.0 / terrain.zoom)
	var km := intervalle(largeur)
	var long := km * 60.0 / maxf(0.001, largeur)
	var o := Vector2(ECHELLE.end.x - 14 - long, ECHELLE.position.y + 30)
	draw_line(o, o + Vector2(long, 0), H.OR, 1.5)
	for i in 3:
		var p := o + Vector2(i * long * 0.5, 0)
		draw_line(p, p - Vector2(0, 3 if i == 1 else 5), H.OR, 1.4)
	var etiquette := ("%d km" % roundi(km)) if km >= 1.0 else km_texte(km)
	var w := gras.get_string_size(etiquette, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(gras, o + Vector2(long / 2 - w / 2, -8), etiquette, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, H.OR)
	if repere != Vector2.INF:
		var r: Vector2 = terrain.ecran(repere)
		draw_circle(r, 17, H.NUIT, false, 4, true)
		draw_circle(r, 16, H.OR, false, 2, true)
		draw_circle(r, 3, H.IVOIRE, true, -1, true)
	if mesurer:
		_mesure(gras)
	if courbes:
		_legende(gras)

# Légende des altitudes, reprise d'etat_major.gd.
func _legende(gras: Font) -> void:
	draw_style_box(H.boite(H.NUIT, H.CUIVRE, 6, true), LEGENDE)
	draw_string(gras, LEGENDE.position + Vector2(15, 22), T.legende if terrain.zoom >= 1.8 else T.legende_loin,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, H.OR)
	for i in 4:
		var x := LEGENDE.position.x + 16 + 88 * i
		draw_rect(Rect2(x, LEGENDE.position.y + 36, 16, 13), Color(["b7c491", "dcbe7a", "ac7046", "f3e5c7"][i]))
		draw_string(gras, Vector2(x + 22, LEGENDE.position.y + 48), ["0 m", "750 m", "2 000 m", "3 000 m"][i],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, H.IVOIRE)

func _mesure(gras: Font) -> void:
	var texte: String = T.mesure_premier
	if not bornes.is_empty():
		var b: Vector2 = bornes[1] if bornes.size() > 1 else terrain.carte(get_local_mouse_position())
		var p: Vector2 = terrain.ecran(bornes[0])
		var q: Vector2 = terrain.ecran(b)
		draw_line(p, q, H.NUIT, 4, true)
		draw_dashed_line(p, q, H.OR, 2, 8, true, true)
		for r in [p, q]:
			draw_circle(r, 7, H.NUIT, true, -1, true)
			draw_arc(r, 6, 0, TAU, 26, H.OR, 2, true)
		texte = T.mesure_km % [km_texte(distance(bornes[0], b)), T.mesure_nouvelle if bornes.size() == 2 else T.mesure_second]
	draw_style_box(H.boite(H.NUIT, H.CUIVRE, 6, true), BANDEAU)
	texte += T.mesure_echap
	var w := gras.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(gras, BANDEAU.get_center() + Vector2(-w / 2, 6), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, H.OR)
