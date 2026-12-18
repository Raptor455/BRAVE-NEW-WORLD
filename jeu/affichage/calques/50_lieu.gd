extends Node2D

# Calque de la fiche de lieu (chantier AF-5) : un clic gauche sur une ville
# ouvre sa fiche (affichage/ecrans/lieu.tscn), un double-clic centre aussi la
# carte sur elle. Le lieu montré est cerclé comme dans cartographe.gd.
# Contrat des calques : affichage/calques/LISEZMOI.md.

const LL = preload("res://affichage/lecture_lieu.gd")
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
	if _dernier[0] == id and t - int(_dernier[1]) < DOUBLE_MS:
		terrain.situer(LL.position(id), maxf(terrain.zoom, ZOOM_CENTRE))
	_dernier = [id, t]
	ouvrir(id)
	return true

# Lieu sous un point de l'écran : celui que le calque des villes a dessiné là,
# sinon le lieu le plus proche à quelques pixels.
func lieu_sous(position: Vector2) -> String:
	for c in get_parent().get_children() if get_parent() != null else []:
		if c != self and c.has_method("lieu_sous"):
			var id: String = c.lieu_sous(position)
			if id != "":
				return id
	return LL.proche(terrain.carte(position), RAYON_PX / terrain.zoom)

# Une armée ou une flotte du joueur sous le clic garde la priorité (la choisir) ;
# celles des autres camps laissent voir la ville. La plaque du nom reste libre.
func _armee_sous(position: Vector2) -> bool:
	if scene == null or scene.get("pions") == null or str(scene.pions.camp) == "":
		return false
	var camp := str(scene.pions.camp)
	for c in scene.calques:
		if c != self and c.has_method("pion_sous") and c.pion_sous(position, camp) != "":
			return true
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
	if scene.get("pions") != null:
		e.choisie = str(scene.pions.choisi)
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
	var q := LL.position(montre)
	if q == Vector2.INF:
		return
	var p: Vector2 = terrain.ecran(q)
	draw_arc(p, 17, 0, TAU, 48, H.IVOIRE, 2.5, true)
	draw_arc(p, 13.5, 0, TAU, 48, H.NUIT, 1.2, true)
