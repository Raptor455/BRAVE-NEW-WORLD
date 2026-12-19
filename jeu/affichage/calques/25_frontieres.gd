extends Node2D

# Carte politique vivante, reprise de campagne.gd (réception des propriétaires) :
# les couleurs des provinces et les traits de frontière suivent les prises et les
# cessions, et la terra incognita n'a ni couleur, ni frontière, ni nom de pays.
# Le calque ne dessine rien lui-même : il donne la liste des maîtres à la géographie
# (geographie.frontieres) puis redemande le relief et les traits (paysage).

const L = preload("res://affichage/lecture_frontieres.gd")
const Geo = preload("res://geographie.gd")

var terrain
var pilote
var _monde_lu := 0       # empreinte [partie, maîtres] déjà appliquée
var _voile_lu := -1      # révision des frontières après notre dernière application
var _lu := -1000

func _process(_dt: float) -> void:
	if terrain == null or terrain.get("geo") == null or not terrain.geo.disponibles:
		return
	var t := Time.get_ticks_msec()
	if t < _lu + 250:
		return
	_lu = t
	appliquer()

# Recalcule la liste si une place a changé de mains ou si le voile a bougé.
func appliquer() -> bool:
	var g = terrain.geo
	var monde = pilote.partie.monde if pilote != null and pilote.get("partie") != null else null
	var empreinte := hash([monde.get_instance_id() if monde != null else 0, L.revision(monde)])
	if empreinte == _monde_lu and g.revision_frontieres == _voile_lu:
		return false
	_monde_lu = empreinte
	var refs: Dictionary = g.references
	var revele := Callable(g, "revele")
	var liste := L.liste(monde, refs.get("proprietaires", []), refs.get("cites", []), revele)
	var change: bool = liste != g.proprietaires
	g.frontieres(liste)
	_voile_lu = g.revision_frontieres
	if change:
		terrain.invalider_relief()
		terrain.paysage.camera(true)
	return change
