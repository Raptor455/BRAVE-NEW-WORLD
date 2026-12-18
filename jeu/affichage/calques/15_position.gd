extends Node2D

# Fiche de position, reprise de cartographe.gd (examiner, fiche) : un clic gauche
# sur la carte hors ville et hors armée montre la région (ou « En campagne »,
# « Au large »), le pays, l'altitude, les coordonnées et la distance à l'armée
# choisie, avec Approcher, Mesurer et Préparer l'ordre. Le calque est le plus bas :
# villes, fiches de lieu et armées prennent leur clic avant lui.
# Rien ici ne touche l'état du jeu : Préparer l'ordre passe par le calque des ordres.

const H = preload("res://affichage/theme.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Geo = preload("res://geographie.gd")
const T = preload("res://affichage/textes_outils.gd").T

const CADRE := Rect2(22, 200, 340, 268)

var terrain
var pilote
var scene
var examen := {}          # {p, nom, pays, altitude, coords, genre}
var panneau: Control
var boutons := {}
var _vue := []
var _lu := 0

func _exit_tree() -> void:
	if is_instance_valid(panneau):
		panneau.queue_free()

# Contrat des calques : le clic gauche dans le vide ouvre la fiche.
func clic(position: Vector2, droit: bool) -> bool:
	if droit or terrain == null or terrain.get("geo") == null or not terrain.geo.disponibles:
		return false
	if scene != null and scene.get("pions") != null and scene.pions.pion_sous(position, "") != "":
		return false
	examiner(terrain.carte(position))
	# Comme l'ancien jeu, l'armée choisie le reste (la fiche donne sa distance) :
	# le calque des armées, qui l'a oubliée en voyant ce clic, la reprend.
	if not examen.is_empty() and scene != null and scene.get("pions") != null and scene.pions.choisi != "":
		for c in scene.get("calques"):
			if c != self and c.get("choisi") is String and c.has_method("pion_sous"):
				c.choisi = scene.pions.choisi
	return not examen.is_empty()

# Ce que la carte dit d'un point (sur la carte de terrain.gd).
func examiner(p: Vector2) -> void:
	var g = terrain.geo
	var q: Dictionary = g.point(p)
	if q.is_empty():
		fermer()
		return
	var id := int(q.province)
	var o = g.proprietaires[id] if id >= 0 and id < g.proprietaires.size() else null
	var region := str(g.regnes.get(id, {}).get("region", "")) if q.terre else ""
	var pays := T.hors_frontieres
	if o != null and q.terre and g.references.pays.has(o):
		pays = str(g.references.pays[o][0])
	var alt: String = T.relief_regional if q.terre else T.mer_ou_lac
	if q.get("alt") != null and q.terre:
		alt = T.altitude % int(q.alt)
	examen = {"p": p, "nom": region if region != "" else (T.en_campagne if q.terre else T.au_large),
		"pays": pays, "altitude": alt, "coords": coordonnees(p), "genre": T.position if q.terre else T.en_mer}
	_ouvrir_panneau()

# « 49,89° N   2,30° E » comme l'ancien jeu.
static func coordonnees(p: Vector2) -> String:
	var x: float = 2.35 + p.x / 90.0
	var y: float = 48.86 - p.y / 111.195
	return ("%.2f° N   %.2f° %s" % [y, absf(x), "E" if x > 0 else "O"]).replace(".", ",")

# Armée ou flotte choisie par le joueur, et sa distance à vol d'oiseau au point examiné.
func distance_armee() -> Array:
	if scene == null or scene.get("pions") == null or pilote == null or scene.pions.choisi == "":
		return []
	var id: String = scene.pions.choisi
	var a: Vector2 = Lecture.position_armee(pilote.partie.monde, id)
	if a == Vector2.INF:
		return []
	var nom := id
	for n in Lecture.pions(pilote.partie.monde):
		if str(n.get("id", "")) == id:
			nom = str(n.get("nom", id))
	return [nom, Geo.km(a).distance_to(Geo.km(examen.p))]

func fermer() -> void:
	examen = {}
	if is_instance_valid(panneau):
		panneau.queue_free()
	panneau = null
	queue_redraw()

func _unhandled_input(e: InputEvent) -> void:
	if not examen.is_empty() and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		fermer()
		get_viewport().set_input_as_handled()

func _process(_dt: float) -> void:
	if terrain == null or examen.is_empty():
		return
	# Un seul écran à la fois : un écran ouvert ferme la fiche de position.
	if scene != null and is_instance_valid(scene.get("ecran")):
		fermer()
		return
	var t := Time.get_ticks_msec()
	if is_instance_valid(panneau) and t >= _lu + 500:
		_lu = t
		panneau.queue_redraw()     # la distance à l'armée suit sa marche
	var vue := [terrain.centre, terrain.zoom]
	if vue != _vue:
		_vue = vue
		queue_redraw()

# Anneau sur le point examiné.
func _draw() -> void:
	if examen.is_empty() or terrain == null:
		return
	var p: Vector2 = terrain.ecran(examen.p)
	draw_arc(p, 16, 0, TAU, 48, H.IVOIRE, 2, true)
	draw_arc(p, 13, 0, TAU, 48, H.NUIT, 1, true)

func _ouvrir_panneau() -> void:
	queue_redraw()
	if scene != null and is_instance_valid(scene.get("ecran")):
		scene.fermer_ecran()
	if not is_instance_valid(panneau):
		panneau = Control.new()
		panneau.position = CADRE.position
		panneau.size = CADRE.size
		panneau.mouse_filter = Control.MOUSE_FILTER_STOP
		panneau.draw.connect(_dessiner_panneau)
		var parent: Node = scene.calque if scene != null and scene.get("calque") != null else self
		parent.add_child(panneau)
		boutons = {
			"fermer": _bouton("×", Rect2(CADRE.size.x - 40, 10, 30, 30), fermer),
			"approcher": _bouton(T.approcher, Rect2(14, 214, 150, 40), _approcher),
			"mesurer": _bouton(T.mesure_ici, Rect2(172, 214, 154, 40), _mesurer),
			"ordre": _bouton(T.preparer_ordre, Rect2(172, 214, 154, 40), _ordre),
		}
	var proche: bool = terrain.zoom >= 30.0 and terrain.centre.distance_to(examen.p) < 0.05
	boutons.approcher.text = T.vue_regionale if proche else T.approcher
	var armee := not distance_armee().is_empty()
	boutons.ordre.visible = armee and _calque_ordres() != null
	boutons.mesurer.visible = not boutons.ordre.visible
	panneau.queue_redraw()

func _bouton(texte: String, r: Rect2, quoi: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	H.habiller(b, 15)
	b.pressed.connect(quoi)
	panneau.add_child(b)
	return b

func _dessiner_panneau() -> void:
	if examen.is_empty():
		return
	var c := panneau
	H.ecrin(c, Rect2(Vector2.ZERO, CADRE.size))
	var gras := H.police("gras")
	var titre := H.police("titre")
	c.draw_string(gras, Vector2(16, 30), examen.genre, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, H.OR)
	c.draw_string(titre, Vector2(16, 62), examen.nom, HORIZONTAL_ALIGNMENT_LEFT, CADRE.size.x - 64, 25, H.IVOIRE)
	c.draw_string(gras, Vector2(16, 86), examen.pays, HORIZONTAL_ALIGNMENT_LEFT, CADRE.size.x - 32, 15, H.IVOIRE.darkened(0.25))
	c.draw_line(Vector2(16, 100), Vector2(CADRE.size.x - 16, 100), H.CUIVRE, 1)
	c.draw_string(titre, Vector2(16, 126), examen.coords, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, H.IVOIRE)
	c.draw_string(gras, Vector2(16, 150), examen.altitude, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, H.IVOIRE.darkened(0.25))
	var d := distance_armee()
	var ligne: String = T.aucune_armee if d.is_empty() else T.distance_armee % [d[0], ("%.1f" % d[1]).replace(".", ",")]
	c.draw_string(gras, Vector2(16, 182), ligne, HORIZONTAL_ALIGNMENT_LEFT, CADRE.size.x - 32, 15, H.OR if not d.is_empty() else H.IVOIRE.darkened(0.25))
	c.draw_line(Vector2(16, 198), Vector2(CADRE.size.x - 16, 198), H.CUIVRE, 1)

func _approcher() -> void:
	var loin: bool = terrain.zoom < 30.0 or terrain.centre.distance_to(examen.p) > 0.05
	terrain.situer(examen.p, 32.0 if loin else 3.0)
	_ouvrir_panneau()

func _outils() -> Node:
	return get_tree().get_first_node_in_group("outils_carte") if is_inside_tree() else null

# Mesurer depuis ce point : la première borne est posée ici.
func _mesurer() -> void:
	var o := _outils()
	if o == null:
		return
	if not o.mesurer:
		o._annoncer(o.action("mesurer"))
	o.bornes.clear()
	o.bornes.append(examen.p)
	fermer()

func _calque_ordres() -> Node:
	for c in (scene.get("calques") if scene != null else []):
		if c != self and c.has_method("clic") and c.has_method("proposer"):
			return c
	return null

# Préparer l'ordre : même chose qu'un clic droit sur ce point (projet à confirmer).
func _ordre() -> void:
	var c := _calque_ordres()
	var p: Vector2 = examen.p
	fermer()
	if c != null:
		c.clic(terrain.ecran(p), true)
