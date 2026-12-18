extends Node2D

# Calque de la fiche de lieu (chantier AF-5) : un clic gauche sur une ville
# ouvre sa fiche (affichage/ecrans/lieu.tscn), un double-clic centre aussi la
# carte sur elle. Le lieu montré est cerclé comme dans cartographe.gd.
# Contrat des calques : affichage/calques/LISEZMOI.md.

const LL = preload("res://affichage/lecture_lieu.gd")
const Lecture = preload("res://affichage/lecture.gd")
const H = preload("res://affichage/theme.gd")
const FICHE := "res://affichage/ecrans/lieu.tscn"
const RAYON_PX := 16.0        # tolérance du clic quand le calque des villes ne dit rien
const DOUBLE_MS := 450
const ZOOM_CENTRE := 6.0

var terrain
var pilote
var scene
var montre := ""              # lieu dont la fiche est ouverte
var _dernier := ["", -100000] # [lieu, temps en ms] du dernier clic, pour le double-clic
var _vue := []

func clic(position: Vector2, droit: bool) -> bool:
	if droit or terrain == null:
		return false
	if _armee_sous(position):
		return false
	var id := lieu_sous(position)
	if id == "":
		return false
	var t := Time.get_ticks_msec()
	var q := LL.position(LL.site_de(pilote.partie.monde, id)) if pilote != null else Vector2.INF
	if _dernier[0] == id and t - int(_dernier[1]) < DOUBLE_MS and q != Vector2.INF:
		terrain.situer(q, maxf(terrain.zoom, ZOOM_CENTRE))
	_dernier = [id, t]
	ouvrir(id)
	return true

# Lieu sous un point de l'écran : celui que le calque des villes a dessiné là
# (dessin ou plaque). Sans ce calque, le lieu de 1607 le plus proche à quelques pixels.
func lieu_sous(position: Vector2) -> String:
	for c in _autres():
		if c.has_method("lieu_sous"):
			return c.lieu_sous(position)
	return Lecture.lieu_proche(terrain.carte(position), RAYON_PX / terrain.zoom)

func _autres() -> Array:
	if scene != null and scene.get("calques") != null:
		return scene.calques.filter(func(c): return c != self)
	return []

# Une armée ou une flotte du joueur sous le clic garde la priorité (la choisir) ;
# celles des autres camps laissent voir la ville. La plaque du nom reste libre.
func _armee_sous(position: Vector2) -> bool:
	if scene == null or scene.get("pions") == null or str(scene.pions.camp) == "":
		return false
	var camp := str(scene.pions.camp)
	for c in _autres():
		if c.has_method("pion_sous"):
			return c.pion_sous(position, camp) != ""
	return scene.pions.pion_sous(position, camp) != ""

# Ouvre la fiche du lieu à la place de l'écran ouvert (un seul à la fois).
func ouvrir(id: String) -> Node:
	montre = id
	if scene == null:
		return null
	scene.fermer_ecran()
	var e = load(FICHE).instantiate()
	e.pilote = pilote
	e.scene = scene
	e.lieu = id
	e.ferme.connect(scene._ecran_ferme.bind(e))
	e.ouvrir.connect(scene.ouvrir_ecran, CONNECT_DEFERRED)
	scene.calque.add_child(e)
	scene.ecran = e
	queue_redraw()
	return e

func _fiche_ouverte() -> bool:
	return scene != null and is_instance_valid(scene.ecran) and scene.ecran.get("lieu") == montre and montre != ""

func _process(_dt: float) -> void:
	if terrain == null:
		return
	var vue := [terrain.centre, terrain.zoom, montre if _fiche_ouverte() else ""]
	if vue != _vue:
		_vue = vue
		queue_redraw()

func _draw() -> void:
	if not _fiche_ouverte():
		return
	var q := LL.position(LL.site_de(pilote.partie.monde, montre)) if pilote != null else Vector2.INF
	if q == Vector2.INF:
		return
	var p: Vector2 = terrain.ecran(q)
	draw_arc(p, 17, 0, TAU, 48, H.IVOIRE, 2.5, true)
	draw_arc(p, 13.5, 0, TAU, 48, H.NUIT, 1.2, true)
