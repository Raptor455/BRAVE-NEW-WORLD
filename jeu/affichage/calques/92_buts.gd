extends Node

# Buts sur la carte, comme l'ancien écran (jeu/buts.gd) : F3 ouvre ou ferme l'écran
# Buts ; le dernier mois avant Utrecht et une capitale occupée arrêtent le temps et
# s'annoncent une fois ; une offre de triomphe ou la fin de la partie arrêtent le temps
# et ouvrent d'office l'écran sur ses échéances. Lit l'état, ne l'écrit jamais ; la
# pause est celle de l'horloge locale.

const Buts = preload("res://simulation/buts.gd")
const LB = preload("res://affichage/lecture_buts.gd")
const L = preload("res://affichage/ecrans/couronnes_lecture.gd")
const T = preload("res://affichage/textes_buts.gd").T

var pilote
var scene
var _attente := 0.0
var _alerte := ""      # alerte déjà annoncée : utrecht, capitale ou ""
var _ouvert := ""      # cas déjà ouvert d'office : offre ou fin (avec son jour)
var _partie = null

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F3 and scene != null:
		get_viewport().set_input_as_handled()
		scene.ouvrir_ecran("buts")

func _process(dt: float) -> void:
	if pilote == null or scene == null:
		return
	if pilote.partie != _partie:
		# Une partie chargée : ce qui était déjà jugé ne se rouvre pas, sauf la fin non tranchée.
		_partie = pilote.partie
		_alerte = ""
		_ouvert = ""
	_attente -= dt
	if _attente > 0.0:
		return
	_attente = 0.5
	var m = pilote.partie.monde
	var c := L.couronne_montree(m, pilote.joueur, str(pilote.mode))
	if Buts.etat(m, c.id).is_empty():
		return
	var e := {"cas": LB.cas(m, c.id)}
	var cas := ""
	if e.cas == "fin":
		cas = "fin|%d" % int(Buts.fin(m).get("jour", 0))
	elif e.cas == "hors" and c.joueur:
		cas = "hors"
	elif e.cas == "offre" and c.joueur:
		cas = "offre"
	if cas != "" and cas != _ouvert:
		_ouvert = cas
		pilote.horloge.en_pause = true
		_montrer()
		return
	var alerte := ""
	if c.joueur and e.cas == "chute":
		alerte = "capitale"
	elif e.cas == "utrecht" and Buts.jours_restants(m) <= 30:
		alerte = "utrecht"
	if alerte != _alerte:
		_alerte = alerte
		if alerte != "":
			pilote.horloge.en_pause = true
			if scene.get("interface") != null:
				scene.interface.annoncer(T.alerte_capitale if alerte == "capitale" else T.alerte_utrecht, 8.0)

# Ouvre l'écran Buts sur ses échéances (sans le refermer s'il est déjà ouvert).
func _montrer() -> void:
	var ouvert = scene.get("ecran")
	if not (is_instance_valid(ouvert) and ouvert.scene_file_path.ends_with("/buts.tscn")):
		scene.ouvrir_ecran("buts")
		ouvert = scene.get("ecran")
	if is_instance_valid(ouvert) and ouvert.has_method("choisir"):
		ouvert.choisir("echeances")
